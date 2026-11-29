-- Cleaning and modelling: raw_transactions (as loaded from Excel) -> a small star schema.
--   customers, products, invoices, invoice_lines (sales only), cancellations, and a sales view.
-- Every rule is logged in cleaning_log so the README numbers come from the database itself.

DROP TABLE IF EXISTS cleaning_log;
CREATE TABLE cleaning_log (step INTEGER, rule TEXT, rows INTEGER);
INSERT INTO cleaning_log VALUES (1, 'raw rows loaded from both Excel sheets', (SELECT COUNT(*) FROM raw_transactions));

-- 1. Exact duplicates. The two yearly sheets overlap in early December 2010, and some lines repeat within a sheet.
DROP TABLE IF EXISTS stg;
CREATE TABLE stg AS SELECT DISTINCT * FROM raw_transactions;
INSERT INTO cleaning_log VALUES (2, 'exact duplicate rows removed', (SELECT COUNT(*) FROM raw_transactions) - (SELECT COUNT(*) FROM stg));

-- 2. Classify every line once, in priority order.
--    Products have a 5-digit code (sometimes with a letter suffix) or a DCGS gift-set code; everything else is
--    postage, fees, manual adjustments or vouchers.
DROP TABLE IF EXISTS stg_typed;
CREATE TABLE stg_typed AS
SELECT *,
       CASE WHEN invoice LIKE 'A%' THEN 'bad_debt_adjustment'
            WHEN NOT (stock_code GLOB '[0-9][0-9][0-9][0-9][0-9]*' OR stock_code LIKE 'DCGS%') THEN 'non_product'
            WHEN invoice LIKE 'C%' THEN 'cancellation'
            WHEN price <= 0 THEN 'zero_price'
            WHEN quantity <= 0 THEN 'stock_adjustment'
            ELSE 'sale' END AS line_type
FROM stg;
INSERT INTO cleaning_log
SELECT 3, 'lines classified as ' || line_type, COUNT(*) FROM stg_typed GROUP BY line_type;

-- 3. Products: one description per code, the most frequent one used on sales.
DROP TABLE IF EXISTS products;
CREATE TABLE products (stock_code TEXT PRIMARY KEY, description TEXT);
INSERT INTO products
WITH ranked AS (
    SELECT stock_code, description,
           ROW_NUMBER() OVER (PARTITION BY stock_code ORDER BY COUNT(*) DESC, description) AS rn
    FROM stg_typed
    WHERE line_type = 'sale' AND description IS NOT NULL
    GROUP BY stock_code, description
), codes AS (SELECT DISTINCT stock_code FROM stg_typed WHERE line_type IN ('sale', 'cancellation'))
SELECT c.stock_code, COALESCE(r.description, '(no description)')
FROM codes c LEFT JOIN ranked r ON r.stock_code = c.stock_code AND r.rn = 1;

-- 4. Customers: the country they buy from most often.
DROP TABLE IF EXISTS customers;
CREATE TABLE customers (customer_id INTEGER PRIMARY KEY, country TEXT);
INSERT INTO customers
WITH ranked AS (
    SELECT customer_id, country,
           ROW_NUMBER() OVER (PARTITION BY customer_id ORDER BY COUNT(DISTINCT invoice) DESC, country) AS rn
    FROM stg_typed
    WHERE customer_id IS NOT NULL AND line_type IN ('sale', 'cancellation')
    GROUP BY customer_id, country
)
SELECT customer_id, country FROM ranked WHERE rn = 1;

-- 5. Invoices (sales and cancellations). Guest checkouts keep a NULL customer.
DROP TABLE IF EXISTS invoices;
CREATE TABLE invoices (invoice_no TEXT PRIMARY KEY, customer_id INTEGER REFERENCES customers, invoice_ts TEXT, country TEXT, is_cancellation INTEGER);
INSERT INTO invoices
SELECT invoice, MAX(customer_id), MIN(invoice_date), MAX(country), invoice LIKE 'C%'
FROM stg_typed WHERE line_type IN ('sale', 'cancellation') GROUP BY invoice;

-- 6. Fact tables.
DROP TABLE IF EXISTS invoice_lines;
CREATE TABLE invoice_lines (invoice_no TEXT REFERENCES invoices, stock_code TEXT REFERENCES products, quantity INTEGER, unit_price REAL, line_total REAL);
INSERT INTO invoice_lines
SELECT invoice, stock_code, quantity, price, ROUND(quantity * price, 2) FROM stg_typed WHERE line_type = 'sale';

DROP TABLE IF EXISTS cancellations;
CREATE TABLE cancellations (invoice_no TEXT REFERENCES invoices, stock_code TEXT REFERENCES products, quantity INTEGER, unit_price REAL, line_total REAL);
INSERT INTO cancellations
SELECT invoice, stock_code, -quantity, price, ROUND(-quantity * price, 2) FROM stg_typed WHERE line_type = 'cancellation';

CREATE INDEX ix_lines_invoice ON invoice_lines (invoice_no);
CREATE INDEX ix_lines_stock ON invoice_lines (stock_code);
CREATE INDEX ix_invoices_customer ON invoices (customer_id);
CREATE INDEX ix_invoices_ts ON invoices (invoice_ts);

-- 7. One flat view for analysis. "fy" runs December to November, so FY2010 = Dec 2009 to Nov 2010
--    (the data starts on 1 Dec 2009, giving two complete years). December 2011 is partial (1-9 Dec).
DROP VIEW IF EXISTS sales;
CREATE VIEW sales AS
SELECT l.invoice_no, i.customer_id, i.invoice_ts, i.country, l.stock_code, p.description,
       l.quantity, l.unit_price, l.line_total,
       strftime('%Y-%m', i.invoice_ts) AS month,
       'FY' || strftime('%Y', date(i.invoice_ts, '+1 month')) AS fy
FROM invoice_lines l
JOIN invoices i ON i.invoice_no = l.invoice_no
JOIN products p ON p.stock_code = l.stock_code;

INSERT INTO cleaning_log VALUES
  (4, 'sale lines kept in invoice_lines', (SELECT COUNT(*) FROM invoice_lines)),
  (5, 'cancelled product lines kept in cancellations', (SELECT COUNT(*) FROM cancellations)),
  (6, 'sale lines with no customer ID (kept for revenue, excluded from customer analysis)',
      (SELECT COUNT(*) FROM invoice_lines l JOIN invoices i USING (invoice_no) WHERE i.customer_id IS NULL)),
  (7, 'customers', (SELECT COUNT(*) FROM customers)),
  (8, 'products', (SELECT COUNT(*) FROM products)),
  (9, 'sales invoices', (SELECT COUNT(*) FROM invoices WHERE is_cancellation = 0));

DROP TABLE stg;
DROP TABLE stg_typed;
DROP TABLE raw_transactions;
VACUUM;
