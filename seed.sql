PRAGMA foreign_keys = ON;
PRAGMA recursive_triggers = ON;
BEGIN IMMEDIATE;

INSERT INTO customers VALUES
(1, 'Анна Волкова', 'anna@example.test'),
(2, 'Борис Громов', 'boris@example.test'),
(3, 'Вера Лукина', 'vera@example.test'),
(4, 'Глеб Серов', 'gleb@example.test');

INSERT INTO categories VALUES
(1, 'Рабочее место'), (2, 'Хранение'), (3, 'Освещение');

INSERT INTO products VALUES
(1, 1, 'DESK-01', 'Подставка для ноутбука', 249000, 1),
(2, 1, 'DESK-02', 'Коврик для стола', 129000, 1),
(3, 2, 'STOR-01', 'Органайзер для кабелей', 49000, 1),
(4, 3, 'LIGHT-01', 'Настольная лампа', 379000, 1),
(5, 2, 'STOR-02', 'Короб для хранения', 89000, 1),
(6, 3, 'LIGHT-02', 'Лампа на прищепке', 159000, 0);

INSERT INTO orders (order_id, customer_id, created_at, shipping_address) VALUES
(101, 1, '2026-12-01 09:00:00', 'Москва, Тестовая улица, 1'),
(102, 2, '2026-12-02 10:30:00', 'Москва, Тестовая улица, 2'),
(103, 1, '2026-12-04 11:15:00', 'Москва, Тестовая улица, 1'),
(104, 3, '2026-12-05 14:00:00', 'Москва, Тестовая улица, 3'),
(105, 2, '2026-12-06 09:30:00', 'Москва, Тестовая улица, 2'),
(106, 4, '2026-12-08 13:00:00', 'Москва, Тестовая улица, 4'),
(107, 3, '2026-12-09 16:15:00', 'Москва, Тестовая улица, 5'),
(108, 4, '2026-12-10 08:15:00', 'Москва, Тестовая улица, 4');

INSERT INTO order_items VALUES
(101, 1, 1, 249000), (101, 3, 2, 49000),
(102, 4, 1, 379000), (102, 2, 1, 129000),
(103, 3, 3, 49000),
(104, 2, 1, 129000), (104, 5, 2, 89000),
(105, 1, 1, 249000),
(106, 5, 1, 89000),
(107, 4, 2, 379000), (107, 3, 1, 49000);

UPDATE orders SET status = 'confirmed' WHERE order_id IN (101,102,103,104,105,107);
INSERT INTO payments VALUES
(101, '2026-12-01 09:12:00', 347000, 'card'),
(102, '2026-12-02 10:54:00', 508000, 'sbp'),
(104, '2026-12-05 14:17:00', 307000, 'card'),
(107, '2026-12-09 16:42:00', 807000, 'sbp');
UPDATE orders SET status = 'shipped' WHERE order_id IN (101,102,107);
UPDATE orders SET status = 'completed' WHERE order_id IN (101,107);
UPDATE orders SET status = 'cancelled' WHERE order_id = 105;

UPDATE products SET price_kopecks = 269000 WHERE product_id = 1;
COMMIT;
