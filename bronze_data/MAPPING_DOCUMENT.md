# Bronze to Silver Mapping Document

## Overview
This document provides SQL transformation templates for converting Bronze layer data into standardized Silver layer entities.

## Customer Standardization

### Matching Logic
Customers are matched across platforms using:
- Email (case-insensitive, trimmed)
- Phone number (normalized: remove spaces, dashes, ensure +61 prefix)

### Data Quality Fixes
```sql
-- Normalize phone numbers
CASE 
    WHEN phone_number LIKE '04%' THEN CONCAT('+61', SUBSTRING(phone_number, 2))
    ELSE REPLACE(REPLACE(phone_number, ' ', ''), '-', '')
END AS normalized_phone

-- Normalize email
LOWER(TRIM(email)) AS normalized_email

-- Normalize name
TRIM(UPPER(full_name)) AS normalized_name
```

### POS Customer Transformation
```sql
SELECT 
    id AS source_customer_id,
    TRIM(full_name) AS name,
    LOWER(TRIM(email)) AS email,
    REPLACE(REPLACE(phone_number, '-', ''), ' ', '') AS phone_number,
    join_date,
    birthday,
    'POS' AS source_system
FROM POS_Customer
WHERE email IS NOT NULL  -- Handle nulls
```

### UberEats Customer Transformation
```sql
SELECT 
    customer_uuid AS source_customer_id,
    TRIM(CONCAT(UPPER(SUBSTRING(first_name, 1, 1)), LOWER(SUBSTRING(first_name, 2)), ' ',
                UPPER(SUBSTRING(last_name, 1, 1)), LOWER(SUBSTRING(last_name, 2)))) AS name,
    LOWER(TRIM(email)) AS email,
    REPLACE(REPLACE(phone_number, '-', ''), ' ', '') AS phone_number,
    DATE(signup_timestamp) AS join_date,
    NULL AS birthday,
    'UberEats' AS source_system
FROM UberEats_Customer
WHERE email IS NOT NULL
```

### DoorDash Customer Transformation
```sql
SELECT 
    user_id AS source_customer_id,
    TRIM(display_name) AS name,
    LOWER(TRIM(primary_email)) AS email,
    CASE 
        WHEN phone_number LIKE '04%' THEN CONCAT('+61', SUBSTRING(phone_number, 2))
        ELSE REPLACE(REPLACE(phone_number, ' ', ''), '-', '')
    END AS phone_number,
    signup_date AS join_date,
    NULL AS birthday,
    'DoorDash' AS source_system
FROM DoorDash_Customer
WHERE primary_email IS NOT NULL
```

## Order Standardization

### POS Order Transformation
```sql
SELECT 
    order_id AS source_order_id,
    customer_id AS source_customer_id,
    order_time AS order_timestamp,
    CASE 
        WHEN status = 'PAID' THEN 'done'
        WHEN status = 'CANCELLED' THEN 'failure'
        ELSE 'unknown'
    END AS order_status,
    total_amount,
    event_id,
    'In-Store' AS channel,
    'POS' AS source_system
FROM POS_Order
```

### UberEats Order Transformation
```sql
SELECT 
    order_uuid AS source_order_id,
    customer_uuid AS source_customer_id,
    created_at AS order_timestamp,
    CASE 
        WHEN order_state = 'COMPLETED' THEN 'done'
        WHEN order_state = 'FAILED' THEN 'failure'
        ELSE 'unknown'
    END AS order_status,
    total_amount,
    NULL AS event_id,
    'UberEats' AS channel,
    'UberEats' AS source_system
FROM UberEats_Order
```

### DoorDash Order Transformation
```sql
SELECT 
    dd_order_id AS source_order_id,
    dd_user_id AS source_customer_id,
    order_date AS order_timestamp,
    CASE 
        WHEN status_code = 1 THEN 'done'
        WHEN status_code = 0 THEN 'created'
        ELSE 'unknown'
    END AS order_status,
    total_cost AS total_amount,
    event_id,
    'DoorDash' AS channel,
    'DoorDash' AS source_system
FROM DoorDash_Order
```

## Order Item Standardization

### POS Order Item
```sql
SELECT 
    order_item_id,
    order_id,
    product_id,
    combo_id,
    quantity,
    discount_rate,
    Original_amount,
    Net_amount,
    'POS' AS source_system
FROM POS_Order_Item
```

### UberEats Order Item
```sql
SELECT 
    order_item_uuid AS order_item_id,
    order_uuid AS order_id,
    -- Match product_ID (text) to Product table via name lookup
    (SELECT product_id FROM KFC_PRODUCT WHERE name = product_ID) AS product_id,
    combo_id,
    quantity,
    discount_rate,
    Original_amount,
    Net_amount,
    'UberEats' AS source_system
FROM UberEats_Order_Item
```

### DoorDash Order Item
```sql
SELECT 
    order_item_id,
    order_id,
    -- Match product_id (text) to Product table via name lookup
    (SELECT product_id FROM KFC_PRODUCT WHERE name = product_id) AS product_id,
    combo_id,
    qty AS quantity,
    discount_rate,
    Original_amount,
    Net_amount,
    'DoorDash' AS source_system
FROM DoorDash_Order_Item
```

## Interaction Consolidation

### Email Interaction
```sql
SELECT 
    id AS event_id,
    customer_id,
    sent_time AS event_timestamp,
    'Email' AS channel,
    subject AS content,
    event_action AS event_type
FROM Email_Interaction
```

### SMS Interaction
```sql
SELECT 
    id AS event_id,
    customer_id,
    sent_time AS event_timestamp,
    'SMS' AS channel,
    message AS content,
    event_action AS event_type
FROM SMS_Interaction
```

### AppPush Interaction
```sql
SELECT 
    id AS event_id,
    customer_id,
    sent_time AS event_timestamp,
    'AppPush' AS channel,
    CONCAT(title, ': ', message) AS content,
    event_action AS event_type
FROM AppPush_Interaction
```

## Key Patterns in Mock Data

### Engineered Insights
1. **Zinger Burger** is the top-selling product (40% higher sales volume)
2. **15-20% discount rate** shows best performance for Zinger Burger
3. **SMS channel** has highest engagement (45% click) and conversion rate (25%)
4. **Fries** co-purchased with Zinger Burger 70% of the time
5. Age groups:
   - 18-25: Prefer combos (60%)
   - 26-35: Mixed preferences
   - 36-50: Prefer individual items (65%)

### Data Quality Issues
- Phone formats: "+61 4XX XXX XXX", "+61-4XX-XXX-XXX", "04XXXXXXXX"
- Email case variations: "user@email.com", "USER@EMAIL.COM", "User@Email.Com"
- Extra whitespace in names and emails
- 5% null emails, 10% null birthdays
- 30% customer overlap across platforms (same email/phone, different formats)

### Marketing Attribution
- 30% of POS and DoorDash orders linked to marketing via event_id
- UberEats orders do not track marketing attribution
- SMS generates 25% conversion (best), Email 20%, AppPush 15%
