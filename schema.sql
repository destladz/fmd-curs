PRAGMA foreign_keys = ON;
PRAGMA recursive_triggers = ON;
BEGIN IMMEDIATE;

CREATE TABLE customers (
    customer_id INTEGER PRIMARY KEY,
    full_name TEXT NOT NULL CHECK (length(trim(full_name)) > 0),
    email TEXT NOT NULL COLLATE NOCASE UNIQUE
        CHECK (email = trim(email) AND instr(email, '@') > 1)
) STRICT;

CREATE TABLE categories (
    category_id INTEGER PRIMARY KEY,
    name TEXT NOT NULL UNIQUE CHECK (length(trim(name)) > 0)
) STRICT;

CREATE TABLE products (
    product_id INTEGER PRIMARY KEY,
    category_id INTEGER NOT NULL REFERENCES categories(category_id),
    sku TEXT NOT NULL UNIQUE CHECK (length(trim(sku)) > 0),
    name TEXT NOT NULL CHECK (length(trim(name)) > 0),
    price_kopecks INTEGER NOT NULL CHECK (price_kopecks BETWEEN 1 AND 100000000),
    active INTEGER NOT NULL DEFAULT 1 CHECK (active IN (0, 1))
) STRICT;

CREATE TABLE orders (
    order_id INTEGER PRIMARY KEY,
    customer_id INTEGER NOT NULL REFERENCES customers(customer_id),
    created_at TEXT NOT NULL
        CHECK (strftime('%Y-%m-%d %H:%M:%S', created_at, '+0 seconds') IS created_at),
    shipping_address TEXT NOT NULL CHECK (length(trim(shipping_address)) > 0),
    status TEXT NOT NULL DEFAULT 'draft'
        CHECK (status IN ('draft', 'confirmed', 'shipped', 'completed', 'cancelled'))
) STRICT;

CREATE TABLE order_items (
    order_id INTEGER NOT NULL REFERENCES orders(order_id),
    product_id INTEGER NOT NULL REFERENCES products(product_id),
    quantity INTEGER NOT NULL CHECK (quantity BETWEEN 1 AND 1000),
    unit_price_kopecks INTEGER NOT NULL CHECK (unit_price_kopecks BETWEEN 1 AND 100000000),
    PRIMARY KEY (order_id, product_id)
) STRICT;

CREATE TABLE payments (
    order_id INTEGER PRIMARY KEY REFERENCES orders(order_id),
    paid_at TEXT NOT NULL
        CHECK (strftime('%Y-%m-%d %H:%M:%S', paid_at, '+0 seconds') IS paid_at),
    amount_kopecks INTEGER NOT NULL CHECK (amount_kopecks > 0),
    method TEXT NOT NULL CHECK (method IN ('card', 'sbp'))
) STRICT;

CREATE INDEX ix_products_category ON products(category_id);
CREATE INDEX ix_orders_customer_date ON orders(customer_id, created_at);
CREATE INDEX ix_orders_status_date ON orders(status, created_at);
CREATE INDEX ix_items_product ON order_items(product_id);

CREATE VIEW v_order_totals AS
SELECT o.order_id, o.customer_id, o.created_at, o.status,
       COUNT(i.product_id) AS line_count,
       COALESCE(SUM(i.quantity * i.unit_price_kopecks), 0) AS total_kopecks
FROM orders AS o
LEFT JOIN order_items AS i ON i.order_id = o.order_id
GROUP BY o.order_id;

CREATE TRIGGER orders_insert_draft
BEFORE INSERT ON orders
WHEN NEW.status <> 'draft'
BEGIN
    SELECT RAISE(ABORT, 'new order must be a draft');
END;

CREATE TRIGGER orders_protect_details
BEFORE UPDATE ON orders
WHEN OLD.order_id <> NEW.order_id OR OLD.customer_id <> NEW.customer_id
  OR OLD.created_at <> NEW.created_at
  OR (OLD.shipping_address <> NEW.shipping_address
      AND (OLD.status <> 'draft' OR NEW.status <> 'draft'))
BEGIN
    SELECT RAISE(ABORT, 'order details are locked');
END;

CREATE TRIGGER orders_validate_transition
BEFORE UPDATE OF status ON orders
WHEN OLD.status <> NEW.status
BEGIN
    SELECT CASE WHEN NOT (
        (OLD.status = 'draft' AND NEW.status IN ('confirmed', 'cancelled'))
        OR (OLD.status = 'confirmed' AND NEW.status IN ('shipped', 'cancelled'))
        OR (OLD.status = 'shipped' AND NEW.status = 'completed')
    ) THEN RAISE(ABORT, 'invalid status transition') END;
    SELECT CASE WHEN NEW.status = 'confirmed' AND NOT EXISTS (
        SELECT 1 FROM order_items WHERE order_id = OLD.order_id
    ) THEN RAISE(ABORT, 'order requires at least one item') END;
    SELECT CASE WHEN NEW.status = 'shipped' AND NOT EXISTS (
        SELECT 1 FROM payments WHERE order_id = OLD.order_id
    ) THEN RAISE(ABORT, 'payment required before shipment') END;
    SELECT CASE WHEN NEW.status = 'cancelled' AND EXISTS (
        SELECT 1 FROM payments WHERE order_id = OLD.order_id
    ) THEN RAISE(ABORT, 'paid order cannot be cancelled') END;
END;

CREATE TRIGGER orders_delete_draft
BEFORE DELETE ON orders
WHEN OLD.status <> 'draft'
BEGIN
    SELECT RAISE(ABORT, 'only drafts may be deleted');
END;

CREATE TRIGGER items_insert_draft
BEFORE INSERT ON order_items
WHEN (SELECT status FROM orders WHERE order_id = NEW.order_id) <> 'draft'
  OR (SELECT active FROM products WHERE product_id = NEW.product_id) = 0
  OR NEW.unit_price_kopecks <> (
      SELECT price_kopecks FROM products WHERE product_id = NEW.product_id
  )
BEGIN
    SELECT RAISE(ABORT, 'item requires a draft and active product at list price');
END;

CREATE TRIGGER items_update_draft
BEFORE UPDATE ON order_items
WHEN OLD.order_id <> NEW.order_id OR OLD.product_id <> NEW.product_id
  OR OLD.unit_price_kopecks <> NEW.unit_price_kopecks
  OR (SELECT status FROM orders WHERE order_id = OLD.order_id) <> 'draft'
BEGIN
    SELECT RAISE(ABORT, 'only draft quantity may be updated');
END;

CREATE TRIGGER items_delete_draft
BEFORE DELETE ON order_items
WHEN (SELECT status FROM orders WHERE order_id = OLD.order_id) <> 'draft'
BEGIN
    SELECT RAISE(ABORT, 'only draft items may be deleted');
END;

CREATE TRIGGER payments_validate
BEFORE INSERT ON payments
BEGIN
    SELECT CASE WHEN EXISTS (
        SELECT 1 FROM payments WHERE order_id = NEW.order_id
    ) THEN RAISE(ABORT, 'order already has a payment') END;
    SELECT CASE WHEN (SELECT status FROM orders WHERE order_id = NEW.order_id)
        IS NOT 'confirmed' THEN RAISE(ABORT, 'order must be confirmed') END;
    SELECT CASE WHEN NEW.paid_at < (
        SELECT created_at FROM orders WHERE order_id = NEW.order_id
    ) THEN RAISE(ABORT, 'payment precedes order') END;
    SELECT CASE WHEN NEW.amount_kopecks IS NOT (
        SELECT total_kopecks FROM v_order_totals WHERE order_id = NEW.order_id
    ) THEN RAISE(ABORT, 'payment must equal order total') END;
END;

CREATE TRIGGER payments_no_update
BEFORE UPDATE ON payments
BEGIN
    SELECT RAISE(ABORT, 'payment is immutable');
END;

CREATE TRIGGER payments_no_delete
BEFORE DELETE ON payments
BEGIN
    SELECT RAISE(ABORT, 'payment is immutable');
END;

COMMIT;
