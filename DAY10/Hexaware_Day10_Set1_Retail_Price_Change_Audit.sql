-- =========================================================
-- HEXAWARE JAVA TRACK - DAY 10 - SET 1
-- RETAIL PRICE CHANGE AUDIT
-- MySQL 8.4 LTS
-- =========================================================
-- Business rule:
-- 1. Do not allow a product price below its cost price.
-- 2. Record every successful product price change in price_audit.
-- 3. Keep the old price, new price, database user and change time.
--
-- Run this script in a fresh MySQL Workbench SQL tab.
-- =========================================================

-- STEP 1: CREATE AND SELECT DATABASE
CREATE DATABASE IF NOT EXISTS RetailPriceAuditDB;
USE RetailPriceAuditDB;

-- STEP 2: CREATE PRODUCTS TABLE
CREATE TABLE IF NOT EXISTS products (
    product_id INT PRIMARY KEY,
    product_name VARCHAR(100) NOT NULL,
    cost_price DECIMAL(10,2) NOT NULL,
    product_price DECIMAL(10,2) NOT NULL,
    CONSTRAINT chk_cost_nonnegative CHECK (cost_price >= 0),
    CONSTRAINT chk_price_nonnegative CHECK (product_price >= 0)
) ENGINE = InnoDB;

-- STEP 3: CREATE PRICE AUDIT TABLE
CREATE TABLE IF NOT EXISTS price_audit (
    audit_id BIGINT PRIMARY KEY AUTO_INCREMENT,
    product_id INT NOT NULL,
    product_name VARCHAR(100) NOT NULL,
    old_price DECIMAL(10,2) NOT NULL,
    new_price DECIMAL(10,2) NOT NULL,
    changed_by VARCHAR(288) NOT NULL,
    changed_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE = InnoDB;

-- STEP 4: INSERT SAMPLE PRODUCTS
INSERT INTO products (product_id, product_name, cost_price, product_price)
VALUES
(1, 'Laptop',     40000.00, 50000.00),
(2, 'Mouse',        300.00,   500.00),
(3, 'Keyboard',     800.00,  1200.00),
(4, 'Monitor',    10000.00, 14000.00),
(5, 'Headphones',  1200.00,  2000.00);

-- Check starting data
SELECT * FROM products;

-- STEP 5: CREATE BEFORE UPDATE TRIGGER
-- Reject a new product price if it is lower than the product cost.
DELIMITER //

CREATE TRIGGER trg_products_before_update_price
BEFORE UPDATE ON products
FOR EACH ROW
BEGIN
    IF NEW.product_price < NEW.cost_price THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Price cannot be lower than cost price';
    END IF;
END //

DELIMITER ;

-- STEP 6: CREATE AFTER UPDATE TRIGGER
-- Record the old and new prices only when the price actually changes.
DELIMITER //

CREATE TRIGGER trg_products_after_update_price
AFTER UPDATE ON products
FOR EACH ROW
BEGIN
    IF NOT (OLD.product_price <=> NEW.product_price) THEN
        INSERT INTO price_audit
            (product_id, product_name, old_price, new_price, changed_by, changed_at)
        VALUES
            (OLD.product_id, NEW.product_name,
             OLD.product_price, NEW.product_price, USER(), CURRENT_TIMESTAMP);
    END IF;
END //

DELIMITER ;

-- STEP 7: TEST 1 - SINGLE-ROW UPDATE
-- Laptop price changes from 50000 to 52000.
UPDATE products
SET product_price = 52000.00
WHERE product_id = 1;

-- Evidence: updated product row
SELECT * FROM products WHERE product_id = 1;

-- Evidence: audit row created by the AFTER UPDATE trigger
SELECT * FROM price_audit WHERE product_id = 1 ORDER BY audit_id;

-- STEP 8: TEST 2 - MULTI-ROW UPDATE
-- One SQL statement updates three products.
-- The row-level AFTER trigger runs once for each changed row.
UPDATE products
SET product_price = product_price * 1.05
WHERE product_id IN (2, 3, 4);

-- Evidence: affected product rows
SELECT * FROM products
WHERE product_id IN (2, 3, 4)
ORDER BY product_id;

-- Evidence: audit rows created for the three products
SELECT * FROM price_audit
WHERE product_id IN (2, 3, 4)
ORDER BY audit_id;

-- STEP 9: TEST 3 - REJECT PRICE BELOW COST
-- This statement is expected to fail with SQLSTATE 45000.
-- Example: Mouse cost is 300; attempted selling price is 250.
UPDATE products
SET product_price = 250.00
WHERE product_id = 2;

-- After the expected error, run these queries separately:
-- The Mouse price should remain unchanged.
SELECT * FROM products WHERE product_id = 2;

-- No audit row should be added for the rejected price change.
SELECT * FROM price_audit WHERE product_id = 2 ORDER BY audit_id;

-- STEP 10: LIST TRIGGERS IN THIS DATABASE
SELECT
    TRIGGER_NAME,
    EVENT_MANIPULATION,
    EVENT_OBJECT_TABLE,
    ACTION_TIMING,
    ACTION_STATEMENT
FROM information_schema.TRIGGERS
WHERE TRIGGER_SCHEMA = DATABASE()
ORDER BY EVENT_OBJECT_TABLE, ACTION_TIMING, TRIGGER_NAME;

-- STEP 11: OPTIONAL - VIEW COMPLETE AUDIT HISTORY
SELECT * FROM price_audit ORDER BY audit_id;

-- =========================================================
-- END OF SCRIPT
-- =========================================================
