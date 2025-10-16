

CREATE WAREHOUSE KFC_wh WITH
  WAREHOUSE_SIZE = XSmall 
  INITIALLY_SUSPENDED = true;

USE WAREHOUSE KFC_wh;

-- In case of re-run, run this before step below
USE SCHEMA BRONZE;
TRUNCATE TABLE BRONZE.POS_Order_Item;
TRUNCATE TABLE BRONZE.UberEats_Order_Item;
TRUNCATE TABLE BRONZE.DoorDash_Order_Item;

DROP SCHEMA SILVER CASCADE;
DROP SCHEMA GOLDEN CASCADE;

-- ============================================================================
-- KFC BRONZE LAYER - SNOWFLAKE SETUP SCRIPT
-- ============================================================================
-- This script creates the Bronze schema and all required tables
-- Then loads data from CSV files uploaded to Snowflake
-- ============================================================================

-- Step 1: Create Bronze Schema
-- ============================================================================
CREATE SCHEMA IF NOT EXISTS BRONZE;
USE SCHEMA BRONZE;

-- Step 2: Create File Format for CSV
-- ============================================================================
CREATE OR REPLACE FILE FORMAT CSV_FORMAT
    TYPE = 'CSV'
    FIELD_DELIMITER = ','
    SKIP_HEADER = 1
    FIELD_OPTIONALLY_ENCLOSED_BY = '"'
    NULL_IF = ('NULL', 'null', '')
    EMPTY_FIELD_AS_NULL = TRUE
    COMPRESSION = 'AUTO';

-- Step 3: Create Internal Stage for CSV Files
-- ============================================================================
CREATE OR REPLACE STAGE BRONZE_STAGE
    FILE_FORMAT = CSV_FORMAT;

-- ============================================================================
-- POS SYSTEM TABLES
-- ============================================================================

-- POS_Customer Table
CREATE OR REPLACE TABLE POS_Customer (
    id INTEGER,
    full_name VARCHAR(255),
    phone_number VARCHAR(50),
    email VARCHAR(255),
    join_date DATE,
    birthday DATE,
    loyalty_card_id VARCHAR(20),
    preferred_store_id INTEGER
);

-- POS_Order Table
CREATE OR REPLACE TABLE POS_Order (
    order_id INTEGER,
    customer_id INTEGER,
    order_time TIMESTAMP,
    status VARCHAR(50),
    total_amount DECIMAL(10,2),
    event_id VARCHAR(50)
);

-- POS_Order_Item Table
CREATE OR REPLACE TABLE POS_Order_Item (
    order_item_id VARCHAR(100),
    order_id INTEGER,
    product_id VARCHAR(50),
    combo_id VARCHAR(50),
    discount_rate DECIMAL(5,2),
    quantity INTEGER,
    Original_amount DECIMAL(10,2),
    Net_amount DECIMAL(10,2)
);

-- ============================================================================
-- PRODUCT TABLES
-- ============================================================================

-- KFC_PRODUCT Table
CREATE OR REPLACE TABLE KFC_PRODUCT (
    product_id VARCHAR(50),
    name VARCHAR(255),
    price DECIMAL(10,2)
);

-- KFC_COMBO Table
CREATE OR REPLACE TABLE KFC_COMBO (
    combo_id VARCHAR(50),
    combo_name VARCHAR(255),
    combo_price DECIMAL(10,2),
    combo_items VARIANT  -- JSON field
);

-- ============================================================================
-- UBEREATS TABLES
-- ============================================================================

-- UberEats_Customer Table
CREATE OR REPLACE TABLE UberEats_Customer (
    customer_uuid VARCHAR(100),
    first_name VARCHAR(255),
    last_name VARCHAR(255),
    email VARCHAR(255),
    phone_number VARCHAR(50),
    signup_timestamp TIMESTAMP,
    delivery_address VARIANT  -- JSON field
);

-- UberEats_Order Table
CREATE OR REPLACE TABLE UberEats_Order (
    order_uuid VARCHAR(100),
    customer_uuid VARCHAR(100),
    created_at TIMESTAMP,
    order_state VARCHAR(50),
    total_amount DECIMAL(10,2)
);

-- UberEats_Order_Item Table
CREATE OR REPLACE TABLE UberEats_Order_Item (
    order_item_uuid VARCHAR(100),
    order_uuid VARCHAR(100),
    product_ID VARCHAR(255),
    combo_id VARCHAR(50),
    discount_rate DECIMAL(5,2),
    quantity INTEGER,
    Original_amount DECIMAL(10,2),
    Net_amount DECIMAL(10,2)
);

-- ============================================================================
-- DOORDASH TABLES
-- ============================================================================

-- DoorDash_Customer Table
CREATE OR REPLACE TABLE DoorDash_Customer (
    user_id BIGINT,
    display_name VARCHAR(255),
    primary_email VARCHAR(255),
    phone_number VARCHAR(50),
    signup_date DATE,
    default_address VARCHAR(500),
    rating_given_avg DECIMAL(3,1),
    referral_code_used VARCHAR(50)
);

-- DoorDash_Order Table
CREATE OR REPLACE TABLE DoorDash_Order (
    dd_order_id BIGINT,
    dd_user_id BIGINT,
    order_date TIMESTAMP,
    status_code INTEGER,
    total_cost DECIMAL(10,2),
    event_id VARCHAR(50)
);

-- DoorDash_Order_Item Table
CREATE OR REPLACE TABLE DoorDash_Order_Item (
    order_item_id BIGINT,
    order_id BIGINT,
    product_id VARCHAR(255),
    combo_id VARCHAR(50),
    qty INTEGER,
    discount_rate DECIMAL(5,2),
    Original_amount DECIMAL(10,2),
    Net_amount DECIMAL(10,2)
);

-- ============================================================================
-- INTERACTION TABLES
-- ============================================================================

-- Email_Interaction Table
CREATE OR REPLACE TABLE Email_Interaction (
    id VARCHAR(50),
    customer_id INTEGER,
    sent_time TIMESTAMP,
    subject VARCHAR(500),
    link VARCHAR(500),
    email VARCHAR(255),
    event_action VARCHAR(50)
);

-- SMS_Interaction Table
CREATE OR REPLACE TABLE SMS_Interaction (
    id VARCHAR(50),
    customer_id INTEGER,
    sent_time TIMESTAMP,
    message VARCHAR(500),
    event_action VARCHAR(50)
);

-- AppPush_Interaction Table
CREATE OR REPLACE TABLE AppPush_Interaction (
    id VARCHAR(50),
    customer_id INTEGER,
    promo_id VARCHAR(50),
    sent_time TIMESTAMP,
    title VARCHAR(255),
    message VARCHAR(500),
    event_action VARCHAR(50)
);


-- ============================================================================
-- DATA LOADING INSTRUCTIONS
-- ============================================================================

--  Upload csv files into "Stages" of your database
--  Snowflake Web UI
--   1. Go to Data > Databases > [YOUR_DATABASE] > BRONZE > Stages > BRONZE_STAGE (look for your database on your left side)
--   2. Click "Upload Files"
--   3. Upload all CSV files

-- STEP 2: After uploading files, run the COPY INTO commands below
-- ============================================================================

-- ============================================================================
-- LOAD DATA FROM STAGE TO TABLES
-- ============================================================================

-- Load POS Data
COPY INTO POS_Customer
FROM @BRONZE_STAGE/POS_Customer.csv
FILE_FORMAT = CSV_FORMAT
ON_ERROR = 'CONTINUE';

COPY INTO POS_Order
FROM @BRONZE_STAGE/POS_Order.csv
FILE_FORMAT = CSV_FORMAT
ON_ERROR = 'CONTINUE';

COPY INTO POS_Order_Item
FROM @BRONZE_STAGE/POS_Order_Item.csv
FILE_FORMAT = CSV_FORMAT
ON_ERROR = 'CONTINUE';

-- Load Product Data
COPY INTO KFC_PRODUCT
FROM @BRONZE_STAGE/KFC_PRODUCT.csv
FILE_FORMAT = CSV_FORMAT
ON_ERROR = 'CONTINUE';

COPY INTO KFC_COMBO
FROM @BRONZE_STAGE/KFC_COMBO.csv
FILE_FORMAT = CSV_FORMAT
ON_ERROR = 'CONTINUE';

-- Load UberEats Data
COPY INTO UberEats_Customer
FROM @BRONZE_STAGE/UberEats_Customer.csv
FILE_FORMAT = CSV_FORMAT
ON_ERROR = 'CONTINUE';

COPY INTO UberEats_Order
FROM @BRONZE_STAGE/UberEats_Order.csv
FILE_FORMAT = CSV_FORMAT
ON_ERROR = 'CONTINUE';

COPY INTO UberEats_Order_Item
FROM @BRONZE_STAGE/UberEats_Order_Item.csv
FILE_FORMAT = CSV_FORMAT
ON_ERROR = 'CONTINUE';

-- Load DoorDash Data
COPY INTO DoorDash_Customer
FROM @BRONZE_STAGE/DoorDash_Customer.csv
FILE_FORMAT = CSV_FORMAT
ON_ERROR = 'CONTINUE';

COPY INTO DoorDash_Order
FROM @BRONZE_STAGE/DoorDash_Order.csv
FILE_FORMAT = CSV_FORMAT
ON_ERROR = 'CONTINUE';

COPY INTO DoorDash_Order_Item
FROM @BRONZE_STAGE/DoorDash_Order_Item.csv
FILE_FORMAT = CSV_FORMAT
ON_ERROR = 'CONTINUE';

-- Load Interaction Data
COPY INTO Email_Interaction
FROM @BRONZE_STAGE/Email_Interaction.csv
FILE_FORMAT = CSV_FORMAT
ON_ERROR = 'CONTINUE';

COPY INTO SMS_Interaction
FROM @BRONZE_STAGE/SMS_Interaction.csv
FILE_FORMAT = CSV_FORMAT
ON_ERROR = 'CONTINUE';

COPY INTO AppPush_Interaction
FROM @BRONZE_STAGE/AppPush_Interaction.csv
FILE_FORMAT = CSV_FORMAT
ON_ERROR = 'CONTINUE';

-- ============================================================================
-- VERIFICATION QUERIES
-- ============================================================================

-- Check row counts for all tables
SELECT 'POS_Customer' AS table_name, COUNT(*) AS row_count FROM POS_Customer
UNION ALL
SELECT 'POS_Order', COUNT(*) FROM POS_Order
UNION ALL
SELECT 'POS_Order_Item', COUNT(*) FROM POS_Order_Item
UNION ALL
SELECT 'KFC_PRODUCT', COUNT(*) FROM KFC_PRODUCT
UNION ALL
SELECT 'KFC_COMBO', COUNT(*) FROM KFC_COMBO
UNION ALL
SELECT 'UberEats_Customer', COUNT(*) FROM UberEats_Customer
UNION ALL
SELECT 'UberEats_Order', COUNT(*) FROM UberEats_Order
UNION ALL
SELECT 'UberEats_Order_Item', COUNT(*) FROM UberEats_Order_Item
UNION ALL
SELECT 'DoorDash_Customer', COUNT(*) FROM DoorDash_Customer
UNION ALL
SELECT 'DoorDash_Order', COUNT(*) FROM DoorDash_Order
UNION ALL
SELECT 'DoorDash_Order_Item', COUNT(*) FROM DoorDash_Order_Item
UNION ALL
SELECT 'Email_Interaction', COUNT(*) FROM Email_Interaction
UNION ALL
SELECT 'SMS_Interaction', COUNT(*) FROM SMS_Interaction
UNION ALL
SELECT 'AppPush_Interaction', COUNT(*) FROM AppPush_Interaction
ORDER BY table_name;

-- Sample data from each table
SELECT 'POS_Customer Sample:' AS info;
SELECT * FROM POS_Customer

SELECT 'UberEats_Order Sample:' AS info;
SELECT * FROM UberEats_Order 

SELECT 'DoorDash_Order_Item Sample:' AS info;
SELECT * FROM DoorDash_Order_Item 
