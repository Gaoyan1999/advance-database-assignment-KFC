-- ============================================================================
-- SILVER LAYER - IMPROVED ETL FROM BRONZE
-- ============================================================================
-- This script creates the Silver layer with cleaner deduplication logic
-- and complete ETL transformations from Bronze layer
-- ============================================================================

-- Create Silver Schema
-- ============================================================================
CREATE SCHEMA IF NOT EXISTS SILVER;
USE SCHEMA SILVER;

-- ============================================================================
-- SILVER LAYER TABLE DEFINITIONS
-- ============================================================================

-- Product Table (Master Data)
-- ============================================================================
CREATE OR REPLACE TABLE Product (
    product_id VARCHAR(50) PRIMARY KEY,
    name VARCHAR(255),
    price DECIMAL(10,2)
);

-- Combo Table (Master Data)
-- ============================================================================
CREATE OR REPLACE TABLE Combo (
    combo_id VARCHAR(50) PRIMARY KEY,
    combo_name VARCHAR(255),
    combo_price DECIMAL(10,2),
    combo_items VARIANT
);

-- Customer Table (Unified across all platforms)
-- ============================================================================
CREATE OR REPLACE TABLE Customer (
    id INTEGER PRIMARY KEY,
    origin_pos_id INTEGER,
    origin_ub_id VARCHAR(100),
    origin_dd_id BIGINT,
    name VARCHAR(255),
    age INTEGER,
    email VARCHAR(255),
    phone_number VARCHAR(50),
    join_date DATE
);

-- Order Table (Unified across all platforms)
-- ============================================================================
CREATE OR REPLACE TABLE _Order (
    id VARCHAR(50) PRIMARY KEY,
    original_order_id VARCHAR(50),
    platform VARCHAR(30),
    order_timestamp TIMESTAMP,
    order_status VARCHAR(50),
    customer_id INTEGER,
    total_amount DECIMAL(10,2),
    event_id VARCHAR(50),
    FOREIGN KEY (customer_id) REFERENCES Customer(id)
);

-- Order_Item Table (Unified across all platforms)
-- ============================================================================
CREATE OR REPLACE TABLE Order_Item (
    order_item_id VARCHAR(50) PRIMARY KEY,
    order_id VARCHAR(50),
    discount_rate DECIMAL(3,2),
    product_id VARCHAR(50),
    combo_id VARCHAR(50),
    quantity INTEGER,
    original_amount DECIMAL(10,2),
    net_amount DECIMAL(10,2),
    FOREIGN KEY (order_id) REFERENCES _Order(id),
    FOREIGN KEY (product_id) REFERENCES Product(product_id),
    FOREIGN KEY (combo_id) REFERENCES Combo(combo_id)
);

-- Customer_Event Table (Consolidated interactions)
-- ============================================================================
CREATE OR REPLACE TABLE Customer_Event (
    event_id VARCHAR(50) PRIMARY KEY,
    event_date DATE,
    customer_id INTEGER,
    channel VARCHAR(20),
    event_type VARCHAR(20),
    is_conversion BOOLEAN,
    FOREIGN KEY (customer_id) REFERENCES Customer(id)
);

-- ============================================================================
-- ETL STEP 1: LOAD PRODUCT AND COMBO MASTER DATA
-- ============================================================================

-- Load Products
INSERT INTO Product (product_id, name, price)
SELECT product_id, name, price 
FROM BRONZE.KFC_PRODUCT;

-- Load Combos
INSERT INTO Combo (combo_id, combo_name, combo_price, combo_items)
SELECT combo_id, combo_name, combo_price, PARSE_JSON(combo_items)
FROM BRONZE.KFC_COMBO;

-- ============================================================================
-- ETL STEP 2: CUSTOMER DEDUPLICATION AND CONSOLIDATION
-- ============================================================================

INSERT INTO Customer (
    id,
    origin_pos_id,
    origin_ub_id,
    origin_dd_id,
    name,
    age,
    email,
    phone_number,
    join_date
)
WITH unified_customers AS (
    -- POS Customers
    SELECT 
        id AS origin_pos_id,
        NULL AS origin_ub_id,
        NULL AS origin_dd_id,
        TRIM(UPPER(full_name)) AS name,
        LOWER(TRIM(email)) AS email,
        CASE 
            WHEN phone_number LIKE '04%' THEN CONCAT('+61', SUBSTRING(phone_number, 2))
            ELSE REPLACE(REPLACE(phone_number, ' ', ''), '-', '')
        END AS phone_number,
        join_date,    
        CASE 
            WHEN birthday IS NOT NULL THEN 
                DATE_PART(year, CURRENT_DATE) - DATE_PART(year, birthday)
                - CASE WHEN TO_DATE(TO_CHAR(CURRENT_DATE, 'MMDD')) < TO_DATE(TO_CHAR(birthday, 'MMDD')) 
                       THEN 1 ELSE 0 END
            ELSE NULL
        END AS age
    FROM BRONZE.POS_Customer
    WHERE email IS NOT NULL

    UNION ALL

    -- UberEats Customers
    SELECT 
        NULL AS origin_pos_id,
        customer_uuid AS origin_ub_id,
        NULL AS origin_dd_id,
        TRIM(UPPER(CONCAT(
            UPPER(SUBSTRING(first_name, 1, 1)), 
            LOWER(SUBSTRING(first_name, 2)), 
            ' ',
            UPPER(SUBSTRING(last_name, 1, 1)), 
            LOWER(SUBSTRING(last_name, 2))
        ))) AS name,
        LOWER(TRIM(email)) AS email,
        CASE 
            WHEN phone_number LIKE '04%' THEN CONCAT('+61', SUBSTRING(phone_number, 2))
            ELSE REPLACE(REPLACE(phone_number, ' ', ''), '-', '')
        END AS phone_number,
        DATE(signup_timestamp) AS join_date,
        NULL AS age
    FROM BRONZE.UberEats_Customer
    WHERE email IS NOT NULL

    UNION ALL

    -- DoorDash Customers
    SELECT
        NULL AS origin_pos_id,
        NULL AS origin_ub_id,
        user_id AS origin_dd_id,
        TRIM(UPPER(display_name)) AS name,
        LOWER(TRIM(primary_email)) AS email,
        CASE 
            WHEN phone_number LIKE '04%' THEN CONCAT('+61', SUBSTRING(phone_number, 2))
            ELSE REPLACE(REPLACE(phone_number, ' ', ''), '-', '')
        END AS phone_number,
        signup_date AS join_date,
        NULL AS age
    FROM BRONZE.DoorDash_Customer
    WHERE primary_email IS NOT NULL
)
-- Deduplicate by email and phone_number
SELECT 
    ROW_NUMBER() OVER (ORDER BY MIN(join_date)) AS id,
    MAX(origin_pos_id) AS origin_pos_id,
    MAX(origin_ub_id) AS origin_ub_id,
    MAX(origin_dd_id) AS origin_dd_id,
    ANY_VALUE(name) AS name,
    MAX(age) AS age,
    ANY_VALUE(email) AS email,
    ANY_VALUE(phone_number) AS phone_number,
    MIN(join_date) AS join_date
FROM unified_customers 
GROUP BY LOWER(TRIM(email)), REPLACE(REPLACE(phone_number, ' ', ''), '-', '');

-- ============================================================================
-- ETL STEP 3: CONSOLIDATE INTERACTIONS INTO CUSTOMER_EVENT TABLE
-- ============================================================================

INSERT INTO Customer_Event (
    event_id,
    event_date,
    customer_id,
    channel,
    event_type,
    is_conversion
)
WITH unified_event AS (
    -- Email Interactions
    SELECT 
        id AS event_id,
        customer_id AS source_customer_id,
        DATE(sent_time) AS event_date,
        'Email' AS channel,
        event_action AS event_type
    FROM BRONZE.Email_Interaction

    UNION ALL

    -- SMS Interactions
    SELECT 
        id AS event_id,
        customer_id AS source_customer_id,
        DATE(sent_time) AS event_date,
        'SMS' AS channel,
        event_action AS event_type
    FROM BRONZE.SMS_Interaction

    UNION ALL

    -- App Push Interactions
    SELECT 
        id AS event_id,
        customer_id AS source_customer_id,
        DATE(sent_time) AS event_date,
        'AppPush' AS channel,
        event_action AS event_type
    FROM BRONZE.AppPush_Interaction
)
SELECT
    e.event_id,
    e.event_date,
    c.id AS customer_id,
    e.channel,
    e.event_type,
    CASE 
        WHEN e.event_type = 'purchase' THEN TRUE
        ELSE FALSE
    END AS is_conversion
FROM unified_event e
LEFT JOIN Customer c
    ON e.source_customer_id = c.origin_pos_id;  -- All interactions reference POS customer_id

-- ============================================================================
-- ETL STEP 4: CONSOLIDATE ORDERS
-- ============================================================================

-- POS Orders
INSERT INTO _Order (
    id, 
    original_order_id, 
    platform, 
    order_timestamp,
    order_status,
    customer_id,
    total_amount, 
    event_id
)
SELECT 
    CONCAT('POS-', o.order_id) AS id,
    o.order_id::VARCHAR AS original_order_id,
    'In-Store' AS platform,
    o.order_time AS order_timestamp,
    CASE 
        WHEN o.status = 'PAID' THEN 'done'
        WHEN o.status = 'CANCELLED' THEN 'failure'
        ELSE 'unknown'
    END AS order_status,
    c.id AS customer_id,
    o.total_amount,
    o.event_id
FROM BRONZE.POS_Order o
LEFT JOIN Customer c ON o.customer_id = c.origin_pos_id;

-- UberEats Orders
INSERT INTO _Order (
    id, 
    original_order_id, 
    platform, 
    order_timestamp,
    order_status,
    customer_id,
    total_amount, 
    event_id
)
SELECT 
    CONCAT('UE-', o.order_uuid) AS id,
    o.order_uuid AS original_order_id,
    'UberEats' AS platform,
    o.created_at AS order_timestamp,
    CASE 
        WHEN o.order_state = 'COMPLETED' THEN 'done'
        WHEN o.order_state = 'FAILED' THEN 'failure'
        ELSE 'unknown'
    END AS order_status,
    c.id AS customer_id,
    o.total_amount,
    NULL AS event_id  -- UberEats doesn't track marketing attribution
FROM BRONZE.UberEats_Order o
LEFT JOIN Customer c ON o.customer_uuid = c.origin_ub_id;

-- DoorDash Orders
INSERT INTO _Order (
    id, 
    original_order_id, 
    platform, 
    order_timestamp,
    order_status,
    customer_id,
    total_amount, 
    event_id
)
SELECT 
    CONCAT('DD-', o.dd_order_id) AS id,
    o.dd_order_id::VARCHAR AS original_order_id,
    'DoorDash' AS platform,
    o.order_date AS order_timestamp,
    CASE 
        WHEN o.status_code = 1 THEN 'done'
        WHEN o.status_code = 0 THEN 'created'
        ELSE 'unknown'
    END AS order_status,
    c.id AS customer_id,
    o.total_cost AS total_amount,
    o.event_id
FROM BRONZE.DoorDash_Order o
LEFT JOIN Customer c ON o.dd_user_id = c.origin_dd_id;

-- ============================================================================
-- ETL STEP 5: CONSOLIDATE ORDER ITEMS
-- ============================================================================

-- POS Order Items
INSERT INTO Order_Item (
    order_item_id, 
    order_id, 
    discount_rate, 
    product_id, 
    combo_id, 
    quantity,
    original_amount, 
    net_amount
)
SELECT 
    oi.order_item_id,
    CONCAT('POS-', oi.order_id) AS order_id,
    oi.discount_rate,
    oi.product_id,
    oi.combo_id,
    oi.quantity,
    oi.Original_amount,
    oi.Net_amount
FROM BRONZE.POS_Order_Item oi;

-- UberEats Order Items (match product names to IDs)
INSERT INTO Order_Item (
    order_item_id, 
    order_id, 
    discount_rate, 
    product_id, 
    combo_id, 
    quantity,
    original_amount, 
    net_amount
)
SELECT 
    oi.order_item_uuid AS order_item_id,
    CONCAT('UE-', oi.order_uuid) AS order_id,
    oi.discount_rate,
    p.product_id,
    c.combo_id,
    oi.quantity,
    oi.Original_amount,
    oi.Net_amount
FROM BRONZE.UberEats_Order_Item oi
LEFT JOIN Product p ON LOWER(TRIM(p.name)) = LOWER(TRIM(oi.product_ID))
LEFT JOIN Combo c ON LOWER(TRIM(c.combo_name)) = LOWER(TRIM(oi.product_ID));

-- DoorDash Order Items (match product names to IDs)
INSERT INTO Order_Item (
    order_item_id, 
    order_id, 
    discount_rate, 
    product_id, 
    combo_id, 
    quantity,
    original_amount, 
    net_amount
)
SELECT 
    CONCAT('DD-', oi.order_item_id) AS order_item_id,
    CONCAT('DD-', oi.order_id) AS order_id,
    oi.discount_rate,
    p.product_id,
    c.combo_id,
    oi.qty AS quantity,
    oi.Original_amount,
    oi.Net_amount
FROM BRONZE.DoorDash_Order_Item oi
LEFT JOIN Product p ON LOWER(TRIM(p.name)) = LOWER(TRIM(oi.product_id))
LEFT JOIN Combo c ON LOWER(TRIM(c.combo_name)) = LOWER(TRIM(oi.product_id));

-- ============================================================================
-- VERIFICATION QUERIES
-- ============================================================================

-- Check Silver layer row counts
SELECT 'Product' AS table_name, COUNT(*) AS row_count FROM Product
UNION ALL
SELECT 'Combo', COUNT(*) FROM Combo
UNION ALL
SELECT 'Customer', COUNT(*) FROM Customer
UNION ALL
SELECT '_Order', COUNT(*) FROM _Order
UNION ALL
SELECT 'Order_Item', COUNT(*) FROM Order_Item
UNION ALL
SELECT 'Customer_Event', COUNT(*) FROM Customer_Event
ORDER BY table_name;

-- Check customer deduplication stats
SELECT 
    SUM(CASE WHEN origin_pos_id IS NOT NULL THEN 1 ELSE 0 END) AS pos_customers,
    SUM(CASE WHEN origin_ub_id IS NOT NULL THEN 1 ELSE 0 END) AS ubereats_customers,
    SUM(CASE WHEN origin_dd_id IS NOT NULL THEN 1 ELSE 0 END) AS doordash_customers,
    COUNT(*) AS unified_customers
FROM Customer;

-- Check order distribution by platform
SELECT 
    platform,
    COUNT(*) AS order_count,
    SUM(total_amount) AS total_revenue
FROM _Order
GROUP BY platform
ORDER BY platform;

-- Check event distribution by channel
SELECT 
    channel,
    event_type,
    COUNT(*) AS event_count,
    SUM(CASE WHEN is_conversion THEN 1 ELSE 0 END) AS conversions
FROM Customer_Event
GROUP BY channel, event_type
ORDER BY channel, event_type;

-- Sample joined data showing customer, order, and event linkage
SELECT 
    c.name,
    c.email,
    o.order_timestamp,
    o.platform,
    o.total_amount,
    o.event_id,
    e.channel AS marketing_channel,
    e.is_conversion
FROM _Order o
JOIN Customer c ON o.customer_id = c.id
LEFT JOIN Customer_Event e ON o.event_id = e.event_id
LIMIT 10;

-- Check for orders with event attribution
SELECT 
    o.platform,
    COUNT(*) AS total_orders,
    SUM(CASE WHEN o.event_id IS NOT NULL THEN 1 ELSE 0 END) AS orders_with_event,
    ROUND(SUM(CASE WHEN o.event_id IS NOT NULL THEN 1 ELSE 0 END)::DECIMAL / COUNT(*) * 100, 2) AS attribution_rate
FROM _Order o
GROUP BY o.platform;

