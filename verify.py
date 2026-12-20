"""Проверка SQLite на копии БД в памяти."""
import sqlite3
import sys
from pathlib import Path

database = Path(sys.argv[1]).resolve()
with sqlite3.connect(database.as_uri() + '?mode=ro', uri=True) as source:
    db = sqlite3.connect(':memory:')
    source.backup(db)
db.execute('PRAGMA foreign_keys = ON')
db.execute('PRAGMA recursive_triggers = ON')

checks = [
    ('T01', "INSERT INTO orders VALUES (999, 888, '2026-12-12 10:00:00', 'Тест', 'draft')", 'FOREIGN KEY'),
    ('T02', 'INSERT INTO order_items VALUES (106, 3, 0, 49000)', 'CHECK'),
    ('T03', 'INSERT INTO order_items VALUES (106, 5, 1, 89000)', 'UNIQUE'),
    ('T04', "UPDATE orders SET status = 'confirmed' WHERE order_id = 108", 'at least one item'),
    ('T05', "UPDATE orders SET status = 'completed' WHERE order_id = 103", 'invalid status transition'),
    ('T06', "UPDATE orders SET status = 'shipped' WHERE order_id = 103", 'payment required'),
    ('T07', "INSERT INTO payments VALUES (103, '2026-12-04 11:30:00', 1, 'card')", 'equal order total'),
    ('T08', "INSERT INTO payments VALUES (101, '2026-12-01 10:00:00', 347000, 'card')", 'already has a payment'),
    ('T09', 'UPDATE order_items SET quantity = 3 WHERE order_id = 101 AND product_id = 3', 'draft quantity'),
    ('T10', "UPDATE orders SET status = 'cancelled' WHERE order_id = 104", 'paid order'),
    ('T11', "INSERT INTO customers VALUES (9, 'Тест', 'ANNA@example.test')", 'UNIQUE'),
    ('T12', 'INSERT INTO order_items VALUES (108, 6, 1, 159000)', 'active product'),
    ('T13', "INSERT INTO payments VALUES (103, '2026-12-03 09:00:00', 147000, 'card')", 'precedes order'),
    ('T14', 'DELETE FROM payments WHERE order_id = 104', 'immutable'),
    ('T15', "INSERT INTO orders VALUES (999, 1, '2026-02-30 10:00:00', 'Тест', 'draft')", 'CHECK'),
    ('T16', 'INSERT INTO order_items VALUES (108, 3, 1, 1)', 'list price'),
]
for code, sql, expected in checks:
    db.execute('SAVEPOINT negative_case')
    try:
        try:
            db.execute(sql)
        except sqlite3.IntegrityError as error:
            assert expected in str(error), (code, str(error))
            print(code, 'OK', str(error))
        else:
            raise AssertionError(f'{code}: операция ошибочно принята')
    finally:
        db.execute('ROLLBACK TO negative_case')
        db.execute('RELEASE negative_case')

db.execute('SAVEPOINT positive_case')
db.execute('INSERT INTO order_items VALUES (108, 3, 2, 49000)')
db.execute("UPDATE orders SET status = 'confirmed' WHERE order_id = 108")
db.execute("INSERT INTO payments VALUES (108, '2026-12-10 08:20:00', 98000, 'card')")
db.execute("UPDATE orders SET status = 'shipped' WHERE order_id = 108")
db.execute("UPDATE orders SET status = 'completed' WHERE order_id = 108")
assert db.execute('SELECT status, total_kopecks FROM v_order_totals WHERE order_id = 108').fetchone() == ('completed', 98000)
db.execute('ROLLBACK TO positive_case')
db.execute('RELEASE positive_case')
assert db.execute('SELECT status, total_kopecks FROM v_order_totals WHERE order_id = 108').fetchone() == ('draft', 0)
print('T17 OK: оформление, оплата, отгрузка, завершение и откат')

assert db.execute('SELECT total_kopecks FROM v_order_totals WHERE order_id = 101').fetchone() == (347000,)
assert db.execute('SELECT price_kopecks FROM products WHERE product_id = 1').fetchone() == (269000,)
print('T18 OK: изменение цены каталога не затронуло оформленный заказ')

assert db.execute('PRAGMA integrity_check').fetchall() == [('ok',)]
assert db.execute('PRAGMA foreign_key_check').fetchall() == []
print('PRAGMA: integrity_check = ok, foreign_key_check = 0 строк')
db.close()
