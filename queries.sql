-- Q1. Карточка заказа № 101.
SELECT i.order_id, p.sku, p.name, i.quantity, i.unit_price_kopecks,
       i.quantity * i.unit_price_kopecks AS line_total_kopecks
FROM order_items AS i JOIN products AS p USING (product_id)
WHERE i.order_id = 101
ORDER BY p.sku;

-- Q2. История заказов покупателя № 1, включая неоплаченные.
SELECT o.order_id, o.created_at, o.status, o.total_kopecks
FROM v_order_totals AS o
WHERE o.customer_id = 1
ORDER BY o.created_at DESC, o.order_id DESC;

-- Q3. Подтверждённые заказы без оплаты.
SELECT o.order_id, o.total_kopecks
FROM v_order_totals AS o
LEFT JOIN payments AS p USING (order_id)
WHERE o.status = 'confirmed' AND p.order_id IS NULL
ORDER BY o.order_id;

-- Q4. Сумма поступивших оплат по способам за декабрь 2026 года.
SELECT method, COUNT(*) AS payment_count, SUM(amount_kopecks) AS paid_kopecks
FROM payments
WHERE paid_at >= '2026-12-01 00:00:00' AND paid_at < '2027-01-01 00:00:00'
GROUP BY method
ORDER BY paid_kopecks DESC, method;

-- Q5. Товары в оплаченных заказах за тот же период.
SELECT p.sku, p.name, SUM(i.quantity) AS units_sold,
       SUM(i.quantity * i.unit_price_kopecks) AS paid_kopecks
FROM payments AS py JOIN order_items AS i USING (order_id)
JOIN products AS p USING (product_id)
WHERE py.paid_at >= '2026-12-01 00:00:00' AND py.paid_at < '2027-01-01 00:00:00'
GROUP BY p.product_id
ORDER BY units_sold DESC, p.sku;

-- Q6. Итоги в разрезе статусов, включая черновики.
SELECT status, COUNT(*) AS order_count, SUM(total_kopecks) AS total_kopecks
FROM v_order_totals
GROUP BY status
ORDER BY status;

-- Q7. Добавление товара и подтверждение черновика № 108.
-- Откат сохраняет исходный набор при повторной демонстрации.
PRAGMA foreign_keys = ON;
PRAGMA recursive_triggers = ON;
SAVEPOINT demo_order;
INSERT INTO order_items (order_id, product_id, quantity, unit_price_kopecks)
SELECT 108, product_id, 2, price_kopecks
FROM products WHERE sku = 'STOR-01' AND active = 1;
UPDATE orders SET status = 'confirmed' WHERE order_id = 108 AND status = 'draft';
SELECT order_id, status, line_count, total_kopecks
FROM v_order_totals WHERE order_id = 108;
ROLLBACK TO demo_order;
RELEASE demo_order;
