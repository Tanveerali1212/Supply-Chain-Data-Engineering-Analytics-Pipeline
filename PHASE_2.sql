
USE db_business;


-- SECTION A: REPORTING LAYER SCHEMA (DDL)
-- Drop in reverse FK order (safe re-run)
DROP TABLE IF EXISTS rpt_order_item;
DROP TABLE IF EXISTS rpt_order;
DROP TABLE IF EXISTS rpt_product;
DROP TABLE IF EXISTS rpt_category;
DROP TABLE IF EXISTS rpt_department;
DROP TABLE IF EXISTS rpt_customer;
DROP TABLE IF EXISTS rpt_shipping;

-- 1. CUSTOMER
CREATE TABLE rpt_customer (
    customer_id   INT           NOT NULL,
    first_name    VARCHAR(100)  NOT NULL,
    last_name     VARCHAR(100)  NOT NULL,
    email         VARCHAR(255),
    segment       VARCHAR(50),
    city          VARCHAR(100),
    state         VARCHAR(100),
    country       VARCHAR(100),
    street        VARCHAR(255),
    zipcode       VARCHAR(20),
    CONSTRAINT pk_customer PRIMARY KEY (customer_id)
);

-- 2. DEPARTMENT
CREATE TABLE rpt_department (
    department_id   INT          NOT NULL,
    department_name VARCHAR(100) NOT NULL,
    market          VARCHAR(100),
    CONSTRAINT pk_department PRIMARY KEY (department_id)
);

-- 3. CATEGORY
CREATE TABLE rpt_category (
    category_id   INT          NOT NULL,
    category_name VARCHAR(100) NOT NULL,
    department_id INT          NOT NULL,
    CONSTRAINT pk_category PRIMARY KEY (category_id),
    CONSTRAINT fk_cat_dept FOREIGN KEY (department_id)
        REFERENCES rpt_department(department_id)
);

-- 4. PRODUCT
CREATE TABLE rpt_product (
    product_id     INT           NOT NULL,
    product_name   VARCHAR(255)  NOT NULL,
    product_price  DECIMAL(10,2),
    product_status TINYINT       DEFAULT 0,
    category_id    INT           NOT NULL,
    CONSTRAINT pk_product  PRIMARY KEY (product_id),
    CONSTRAINT fk_prod_cat FOREIGN KEY (category_id)
        REFERENCES rpt_category(category_id)
);

-- 5. SHIPPING (lookup)
CREATE TABLE rpt_shipping (
    shipping_mode VARCHAR(50) NOT NULL,
    CONSTRAINT pk_shipping PRIMARY KEY (shipping_mode)
);

-- 6. ORDER
CREATE TABLE rpt_order (
    order_id           INT           NOT NULL,
    customer_id        INT           NOT NULL,
    order_date         DATETIME,
    shipping_date      DATETIME,
    shipping_mode      VARCHAR(50),
    days_real          INT,
    days_scheduled     INT,
    delivery_status    VARCHAR(50),
    late_delivery_risk TINYINT       DEFAULT 0,
    order_status       VARCHAR(50),
    order_city         VARCHAR(100),
    order_state        VARCHAR(100),
    order_country      VARCHAR(100),
    order_region       VARCHAR(100),
    order_zipcode      VARCHAR(20),
    benefit_per_order  DECIMAL(10,2),
    order_profit       DECIMAL(10,2),
    CONSTRAINT pk_order    PRIMARY KEY (order_id),
    CONSTRAINT fk_ord_cust FOREIGN KEY (customer_id)
        REFERENCES rpt_customer(customer_id),
    CONSTRAINT fk_ord_ship FOREIGN KEY (shipping_mode)
        REFERENCES rpt_shipping(shipping_mode)
);

-- 7. ORDER_ITEM (weak entity)
CREATE TABLE rpt_order_item (
    order_item_id      INT           NOT NULL,
    order_id           INT           NOT NULL,
    product_id         INT           NOT NULL,
    quantity           INT,
    item_discount      DECIMAL(10,2),
    item_discount_rate DECIMAL(5,4),
    item_product_price DECIMAL(10,2),
    item_profit_ratio  DECIMAL(10,4),
    sales              DECIMAL(10,2),
    order_item_total   DECIMAL(10,2),
    payment_type       VARCHAR(50),
    CONSTRAINT pk_order_item   PRIMARY KEY (order_item_id),
    CONSTRAINT fk_item_order   FOREIGN KEY (order_id)
        REFERENCES rpt_order(order_id),
    CONSTRAINT fk_item_product FOREIGN KEY (product_id)
        REFERENCES rpt_product(product_id)
);

SELECT 'Schema created successfully.' AS status;


-- Section B data migration(Staging -> Reporting)



SET FOREIGN_KEY_CHECKS = 0;

INSERT INTO rpt_customer (
    customer_id, first_name, last_name, email,
    segment, city, state, country, street, zipcode
)
SELECT DISTINCT
    `Customer Id`,
    `Customer Fname`,
    `Customer Lname`,
    `Customer Email`,
    `Customer Segment`,
    `Customer City`,
    `Customer State`,
    `Customer Country`,
    `Customer Street`,
    `Customer Zipcode`
FROM complete_dataset_staged
WHERE `Customer Id` IS NOT NULL
ON DUPLICATE KEY UPDATE
    first_name = VALUES(first_name),
    last_name  = VALUES(last_name),
    email      = VALUES(email),
    segment    = VALUES(segment),
    city       = VALUES(city),
    state      = VALUES(state),
    country    = VALUES(country),
    street     = VALUES(street),
    zipcode    = VALUES(zipcode);

-- B2. DEPARTMENTS
INSERT INTO rpt_department (department_id, department_name, market)
SELECT DISTINCT
    `Department Id`,
    `Department Name`,
    `Market`
FROM complete_dataset_staged
WHERE `Department Id` IS NOT NULL
ON DUPLICATE KEY UPDATE
    department_name = VALUES(department_name),
    market          = VALUES(market);

-- B3. CATEGORIES
INSERT INTO rpt_category (category_id, category_name, department_id)
SELECT DISTINCT
    `Category Id`,
    `Category Name`,
    `Department Id`
FROM complete_dataset_staged
WHERE `Category Id` IS NOT NULL
ON DUPLICATE KEY UPDATE
    category_name = VALUES(category_name),
    department_id = VALUES(department_id);

-- B4. PRODUCTS
INSERT INTO rpt_product (product_id, product_name, product_price, product_status, category_id)
SELECT DISTINCT
    `Product Card Id`,
    `Product Name`,
    `Product Price`,
    `Product Status`,
    `Product Category Id`
FROM complete_dataset_staged
WHERE `Product Card Id` IS NOT NULL
ON DUPLICATE KEY UPDATE
    product_name   = VALUES(product_name),
    product_price  = VALUES(product_price),
    product_status = VALUES(product_status);

-- B5. SHIPPING MODES
INSERT INTO rpt_shipping (shipping_mode)
SELECT DISTINCT `Shipping Mode`
FROM complete_dataset_staged
WHERE `Shipping Mode` IS NOT NULL
ON DUPLICATE KEY UPDATE shipping_mode = shipping_mode;

-- B6. ORDERS (one row per Order Id using ANY_VALUE)
INSERT INTO rpt_order (
    order_id, customer_id, order_date, shipping_date,
    shipping_mode, days_real, days_scheduled,
    delivery_status, late_delivery_risk, order_status,
    order_city, order_state, order_country, order_region, order_zipcode,
    benefit_per_order, order_profit
)
SELECT
    `Order Id`,
    ANY_VALUE(`Order Customer Id`),
    ANY_VALUE(STR_TO_DATE(`order date (DateOrders)`, '%Y-%m-%d %H:%i:%s')),
    ANY_VALUE(STR_TO_DATE(`shipping date (DateOrders)`, '%Y-%m-%d %H:%i:%s')),
    ANY_VALUE(`Shipping Mode`),
    ANY_VALUE(`Days for shipping (real)`),
    ANY_VALUE(`Days for shipment (scheduled)`),
    ANY_VALUE(`Delivery Status`),
    ANY_VALUE(`Late_delivery_risk`),
    ANY_VALUE(`Order Status`),
    ANY_VALUE(`Order City`),
    ANY_VALUE(`Order State`),
    ANY_VALUE(`Order Country`),
    ANY_VALUE(`Order Region`),
    ANY_VALUE(`Order Zipcode`),
    ANY_VALUE(`Benefit per order`),
    ANY_VALUE(`Order Profit Per Order`)
FROM complete_dataset_staged
WHERE `Order Id` IS NOT NULL
GROUP BY `Order Id`
ON DUPLICATE KEY UPDATE
    customer_id        = VALUES(customer_id),
    order_date         = VALUES(order_date),
    shipping_date      = VALUES(shipping_date),
    shipping_mode      = VALUES(shipping_mode),
    days_real          = VALUES(days_real),
    days_scheduled     = VALUES(days_scheduled),
    delivery_status    = VALUES(delivery_status),
    late_delivery_risk = VALUES(late_delivery_risk),
    order_status       = VALUES(order_status),
    order_city         = VALUES(order_city),
    order_state        = VALUES(order_state),
    order_country      = VALUES(order_country),
    order_region       = VALUES(order_region),
    order_zipcode      = VALUES(order_zipcode),
    benefit_per_order  = VALUES(benefit_per_order),
    order_profit       = VALUES(order_profit);

-- B7. ORDER ITEMS
INSERT INTO rpt_order_item (
    order_item_id, order_id, product_id,
    quantity, item_discount, item_discount_rate,
    item_product_price, item_profit_ratio,
    sales, order_item_total, payment_type
)
SELECT DISTINCT
    `Order Item Id`,
    `Order Id`,
    `Order Item Cardprod Id`,
    `Order Item Quantity`,
    `Order Item Discount`,
    `Order Item Discount Rate`,
    `Order Item Product Price`,
    `Order Item Profit Ratio`,
    `Sales`,
    `Order Item Total`,
    `Type`
FROM complete_dataset_staged
WHERE `Order Item Id` IS NOT NULL
ON DUPLICATE KEY UPDATE
    order_id           = VALUES(order_id),
    product_id         = VALUES(product_id),
    quantity           = VALUES(quantity),
    item_discount      = VALUES(item_discount),
    item_discount_rate = VALUES(item_discount_rate),
    item_product_price = VALUES(item_product_price),
    item_profit_ratio  = VALUES(item_profit_ratio),
    sales              = VALUES(sales),
    order_item_total   = VALUES(order_item_total),
    payment_type       = VALUES(payment_type);

SET FOREIGN_KEY_CHECKS = 1;

SELECT 'Migration complete.' AS status;

-- SECTION C: BUSINESS INTELLIGENCE QUERIES


-- C1: Revenue Analysis
SELECT '>>> C1: Revenue Analysis — Total Revenue Per Year <<<' AS QUERY_RUNNING;
SELECT
    YEAR(o.order_date)                     AS order_year,
    ROUND(SUM(oi.order_item_total), 2)     AS total_revenue,
    ROUND(SUM(oi.sales), 2)               AS total_sales,
    ROUND(SUM(o.order_profit), 2)         AS total_profit,
    COUNT(DISTINCT o.order_id)            AS total_orders
FROM rpt_order o
JOIN rpt_order_item oi ON o.order_id = oi.order_id
GROUP BY YEAR(o.order_date)
ORDER BY order_year;

-- C2: Top 5 Customers by Spend
SELECT '>>> C2: Customer Insights — Top 5 Customers by Spend <<<' AS QUERY_RUNNING;
SELECT
    c.customer_id,
    CONCAT(c.first_name, ' ', c.last_name) AS customer_name,
    c.segment,
    c.country,
    COUNT(DISTINCT o.order_id)             AS total_orders,
    ROUND(SUM(oi.order_item_total), 2)     AS total_spent,
    ROUND(AVG(oi.order_item_total), 2)     AS avg_order_value
FROM rpt_customer c
JOIN rpt_order o       ON c.customer_id = o.customer_id
JOIN rpt_order_item oi ON o.order_id    = oi.order_id
GROUP BY c.customer_id, customer_name, c.segment, c.country
ORDER BY total_spent DESC
LIMIT 5;

-- C3: Monthly Sales Q1 vs Q4
SELECT '>>> C3: Trend Analysis — Monthly Sales Q1 vs Q4 <<<' AS QUERY_RUNNING;
SELECT
    YEAR(o.order_date)                 AS yr,
    MONTHNAME(o.order_date)            AS month_name,
    CASE
        WHEN MONTH(o.order_date) BETWEEN 1  AND 3  THEN 'Q1'
        WHEN MONTH(o.order_date) BETWEEN 10 AND 12 THEN 'Q4'
    END                                AS quarter,
    ROUND(SUM(oi.order_item_total), 2) AS monthly_revenue,
    COUNT(DISTINCT o.order_id)         AS order_count
FROM rpt_order o
JOIN rpt_order_item oi ON o.order_id = oi.order_id
WHERE MONTH(o.order_date) IN (1,2,3,10,11,12)
GROUP BY yr, month_name, quarter, MONTH(o.order_date)
ORDER BY yr, MONTH(o.order_date);

-- C4: Late Delivery Rate by Shipping Mode
SELECT '>>> C4 (Bonus): Late Delivery Rate by Shipping Mode <<<' AS QUERY_RUNNING;
SELECT
    shipping_mode,
    COUNT(*)                                              AS total_orders,
    SUM(late_delivery_risk)                               AS late_deliveries,
    ROUND(100.0 * SUM(late_delivery_risk) / COUNT(*), 2) AS late_pct
FROM rpt_order
GROUP BY shipping_mode
ORDER BY late_pct DESC;

-- C5: Top 5 Products by Revenue
SELECT '>>> C5 (Bonus): Top 5 Products by Revenue <<<' AS QUERY_RUNNING;
SELECT
    p.product_name,
    cat.category_name,
    SUM(oi.quantity)                           AS units_sold,
    ROUND(SUM(oi.order_item_total), 2)         AS total_revenue,
    ROUND(AVG(oi.item_profit_ratio) * 100, 2)  AS avg_profit_pct
FROM rpt_product p
JOIN rpt_category cat  ON p.category_id = cat.category_id
JOIN rpt_order_item oi ON p.product_id  = oi.product_id
GROUP BY p.product_id, p.product_name, cat.category_name
ORDER BY total_revenue DESC
LIMIT 5;

-- C6: Revenue by Customer Segment
SELECT '>>> C6 (Bonus): Revenue by Customer Segment <<<' AS QUERY_RUNNING;
SELECT
    c.segment,
    COUNT(DISTINCT c.customer_id)          AS customers,
    COUNT(DISTINCT o.order_id)             AS orders,
    ROUND(SUM(oi.order_item_total), 2)     AS total_revenue,
    ROUND(AVG(oi.order_item_total), 2)     AS avg_order_value
FROM rpt_customer c
JOIN rpt_order o       ON c.customer_id = o.customer_id
JOIN rpt_order_item oi ON o.order_id    = oi.order_id
GROUP BY c.segment
ORDER BY total_revenue DESC;

SELECT 'All queries complete.' AS final_status;