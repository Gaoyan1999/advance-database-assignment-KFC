-- ============================================================================
-- GOLDEN LAYER - SCHEMA CREATION & ETL FROM SILVER
-- ============================================================================
-- This script creates the Golden layer schema and business summary tables,
-- then performs aggregations from Silver layer to create analytical insights
-- ============================================================================

-- Create Golden Schema
-- ============================================================================
CREATE SCHEMA IF NOT EXISTS GOLDEN;
USE SCHEMA GOLDEN;

-- ============================================================================
-- GOLDEN LAYER TABLE DEFINITIONS
-- ============================================================================

-- Sales Summary
-- Purpose: Identify top-performing products and optimal discount rates
-- Business Question: "What product should we promote? What discount should we apply?"
-- ============================================================================
CREATE OR REPLACE TABLE Sales_Summary (
    date DATE,
    product_name VARCHAR(255),
    total_sales DECIMAL(15,2),
    discount_rate DECIMAL(5,2),
    order_count INTEGER,
    avg_order_value DECIMAL(10,2)
);

-- Top Sales Summary
-- Purpose: Reveal customer preferences by age demographic
-- Business Question: "What are customer preferences by age group?"
-- ============================================================================
CREATE OR REPLACE TABLE Top_Sales_Summary (
    age_group VARCHAR(50),
    rank INTEGER,
    product_name VARCHAR(255),
    total_sales DECIMAL(15,2),
    order_count INTEGER
);

-- Engagement Summary
-- Purpose: Measure customer interaction across marketing channels
-- Business Question: "Which channel has the highest engagement?"
-- ============================================================================
CREATE OR REPLACE TABLE Engagement_Summary (
    date DATE,
    channel VARCHAR(50),
    total_events INTEGER,
    unique_users INTEGER,
    click_events INTEGER,
    click_rate DECIMAL(5,4)
);

-- Conversion Summary
-- Purpose: Track which channels drive actual purchases
-- Business Question: "Which channel should we prioritize for campaigns?"
-- ============================================================================
CREATE OR REPLACE TABLE Conversion_Summary (
    date DATE,
    channel VARCHAR(50),
    total_engaged_users INTEGER,
    total_converted_users INTEGER,
    conversion_rate DECIMAL(5,4),
    total_amount DECIMAL(15,2),
    revenue_per_user DECIMAL(10,2)
);

-- Product Co-Purchase Summary
-- Purpose: Identify products frequently purchased together
-- Business Question: "What co-products should we bundle in combos?"
-- ============================================================================
CREATE OR REPLACE TABLE Product_CoPurchase_Summary (
    product_name VARCHAR(255),
    co_purchased_item VARCHAR(255),
    main_purchase_count INTEGER,
    co_purchase_count INTEGER,
    both_purchase_count INTEGER,
    lift_score DECIMAL(10,4),
    total_revenue DECIMAL(15,2),  
    avg_revenue_per_pair DECIMAL(10,2)
);

-- ============================================================================
-- ETL STEP 1: SALES SUMMARY
-- ============================================================================
-- Aggregates revenue by product and discount rate to identify top performers

INSERT INTO Sales_Summary (
    date, product_name, total_sales, discount_rate, order_count, avg_order_value
)
WITH order_items_enriched AS (
    SELECT 
        DATE_TRUNC('month', o.order_timestamp) AS date,
        COALESCE(p.name, c.combo_name) AS product_name,
        oi.discount_rate,
        oi.net_amount,
        o.id AS order_id
    FROM SILVER.Order_Item oi
    JOIN SILVER._Order o ON oi.order_id = o.id
    LEFT JOIN SILVER.Product p ON oi.product_id = p.product_id
    LEFT JOIN SILVER.Combo c ON oi.combo_id = c.combo_id
    WHERE o.order_status = 'done'
)
SELECT 
    date,
    product_name,
    SUM(net_amount) AS total_sales,
    discount_rate,
    COUNT(DISTINCT order_id) AS order_count,
    AVG(net_amount) AS avg_order_value
FROM order_items_enriched
GROUP BY date, product_name, discount_rate
ORDER BY date DESC, total_sales DESC;

-- ============================================================================
-- ETL STEP 2: TOP SALES SUMMARY
-- ============================================================================
-- Ranks best-selling products within age groups

INSERT INTO Top_Sales_Summary (
    age_group, rank, product_name, total_sales, order_count
)
WITH customer_age_groups AS (
    SELECT 
        id AS customer_id,
        CASE 
            WHEN age BETWEEN 18 AND 25 THEN '18-25'
            WHEN age BETWEEN 26 AND 35 THEN '26-35'
            WHEN age BETWEEN 36 AND 45 THEN '36-45'
            WHEN age BETWEEN 46 AND 55 THEN '46-55'
            WHEN age > 55 THEN '56+'
            ELSE 'Unknown'
        END AS age_group
    FROM SILVER.Customer
    WHERE age IS NOT NULL
),
product_sales_by_age AS (
    SELECT 
        cag.age_group,
        COALESCE(p.name, c.combo_name) AS product_name,
        SUM(oi.net_amount) AS total_sales,
        COUNT(DISTINCT o.id) AS order_count
    FROM SILVER._Order o
    JOIN customer_age_groups cag ON o.customer_id = cag.customer_id
    JOIN SILVER.Order_Item oi ON o.id = oi.order_id
    LEFT JOIN SILVER.Product p ON oi.product_id = p.product_id
    LEFT JOIN SILVER.Combo c ON oi.combo_id = c.combo_id
    WHERE o.order_status = 'done'
    GROUP BY cag.age_group, product_name
),
ranked_products AS (
    SELECT 
        age_group,
        product_name,
        total_sales,
        order_count,
        ROW_NUMBER() OVER (PARTITION BY age_group ORDER BY total_sales DESC) AS rank
    FROM product_sales_by_age
)
SELECT 
    age_group,
    rank,
    product_name,
    total_sales,
    order_count
FROM ranked_products
WHERE rank <= 3
ORDER BY age_group, rank;

-- ============================================================================
-- ETL STEP 3: ENGAGEMENT SUMMARY
-- ============================================================================
-- Measures interaction rates across email, SMS, and app push channels

INSERT INTO Engagement_Summary (
    date, channel, total_events, unique_users, click_events, click_rate
)
WITH event_metrics AS (
    SELECT 
        DATE_TRUNC('month', event_date) AS date,
        channel,
        COUNT(*) AS total_events,
        COUNT(DISTINCT customer_id) AS unique_users,
        SUM(CASE WHEN event_type = 'click' THEN 1 ELSE 0 END) AS click_events
    FROM SILVER.Customer_Event
    GROUP BY DATE_TRUNC('month', event_date), channel
)
SELECT 
    date,
    channel,
    total_events,
    unique_users,
    click_events,
    CASE 
        WHEN total_events > 0 THEN click_events::DECIMAL / total_events 
        ELSE 0 
    END AS click_rate
FROM event_metrics
ORDER BY date DESC, channel;

-- ============================================================================
-- ETL STEP 4: CONVERSION SUMMARY
-- ============================================================================
-- Analyzes relationship between marketing engagement and purchase behavior

INSERT INTO Conversion_Summary (
    date, channel, total_engaged_users, total_converted_users, 
    conversion_rate, total_amount, revenue_per_user
)
WITH engaged_users AS (
    SELECT 
        DATE_TRUNC('month', e.event_date) AS date,
        e.channel,
        e.customer_id,
        MAX(CASE WHEN e.event_type IN ('click', 'purchase') THEN 1 ELSE 0 END) AS is_engaged
    FROM SILVER.Customer_Event e
    GROUP BY DATE_TRUNC('month', e.event_date), e.channel, e.customer_id
),
converted_users AS (
    SELECT 
        DATE_TRUNC('month', o.order_timestamp) AS date,
        e.channel,
        o.customer_id,
        SUM(o.total_amount) AS total_amount
    FROM SILVER._Order o
    JOIN SILVER.Customer_Event e ON o.event_id = e.event_id
    WHERE o.order_status = 'done'
        AND e.is_conversion = TRUE
    GROUP BY DATE_TRUNC('month', o.order_timestamp), e.channel, o.customer_id
),
conversion_metrics AS (
    SELECT 
        eu.date,
        eu.channel,
        COUNT(DISTINCT eu.customer_id) AS total_engaged_users,
        COUNT(DISTINCT cu.customer_id) AS total_converted_users,
        SUM(COALESCE(cu.total_amount, 0)) AS total_amount
    FROM engaged_users eu
    LEFT JOIN converted_users cu 
        ON eu.date = cu.date 
        AND eu.channel = cu.channel 
        AND eu.customer_id = cu.customer_id
    WHERE eu.is_engaged = 1
    GROUP BY eu.date, eu.channel
)
SELECT 
    date,
    channel,
    total_engaged_users,
    total_converted_users,
    CASE 
        WHEN total_engaged_users > 0 THEN total_converted_users::DECIMAL / total_engaged_users 
        ELSE 0 
    END AS conversion_rate,
    total_amount,
    CASE 
        WHEN total_converted_users > 0 THEN total_amount / total_converted_users 
        ELSE 0 
    END AS revenue_per_user
FROM conversion_metrics
ORDER BY date DESC, channel;

-- ============================================================================
-- ETL STEP 5: PRODUCT CO-PURCHASE SUMMARY
-- ============================================================================
-- Identifies products frequently purchased together using lift scores

INSERT INTO Product_CoPurchase_Summary (
    product_name, co_purchased_item, main_purchase_count, 
    co_purchase_count, both_purchase_count, lift_score, total_revenue,avg_revenue_per_pair
)
WITH product_orders AS (
    SELECT 
        o.id AS order_id,
        oi.order_item_id,
        COALESCE(p.name, c.combo_name) AS product_name,
        oi.net_amount
    FROM SILVER._Order o
    JOIN SILVER.Order_Item oi ON o.id = oi.order_id
    LEFT JOIN SILVER.Product p ON oi.product_id = p.product_id
    LEFT JOIN SILVER.Combo c ON oi.combo_id = c.combo_id
    WHERE o.order_status = 'done'
),
total_orders AS (
    SELECT COUNT(DISTINCT order_id) AS total_order_count
    FROM product_orders
),
product_purchase_counts AS (
    SELECT 
        product_name,
        COUNT(DISTINCT order_id) AS purchase_count
    FROM product_orders
    GROUP BY product_name
),
co_purchase_pairs AS (
    SELECT 
        p1.product_name AS product_name,
        p2.product_name AS co_purchased_item,
        COUNT(DISTINCT p1.order_id) AS both_purchase_count,
        SUM(p1.net_amount + p2.net_amount) AS total_revenue,
        AVG(p1.net_amount + p2.net_amount) AS avg_revenue_per_pair
    FROM product_orders p1
    JOIN product_orders p2 
        ON p1.order_id = p2.order_id 
        AND p1.order_item_id <> p2.order_item_id
        AND p1.product_name < p2.product_name  -- Avoid duplicates and self-pairs
    GROUP BY p1.product_name, p2.product_name
),
lift_calculations AS (
    SELECT 
        cpp.product_name,
        cpp.co_purchased_item,
        ppc1.purchase_count AS main_purchase_count,
        ppc2.purchase_count AS co_purchase_count,
        cpp.both_purchase_count,
        cpp.total_revenue,
        cpp.avg_revenue_per_pair,
        -- Lift = P(A and B) / (P(A) * P(B))
        CASE 
            WHEN ppc1.purchase_count > 0 AND ppc2.purchase_count > 0 THEN
                (cpp.both_purchase_count::DECIMAL / tot.total_order_count) / 
                ((ppc1.purchase_count::DECIMAL / tot.total_order_count) * 
                 (ppc2.purchase_count::DECIMAL / tot.total_order_count))
            ELSE 0
        END AS lift_score
    FROM co_purchase_pairs cpp
    JOIN product_purchase_counts ppc1 ON cpp.product_name = ppc1.product_name
    JOIN product_purchase_counts ppc2 ON cpp.co_purchased_item = ppc2.product_name
    CROSS JOIN total_orders tot
)
SELECT 
    product_name,
    co_purchased_item,
    main_purchase_count,
    co_purchase_count,
    both_purchase_count,
    lift_score,
    total_revenue,
    avg_revenue_per_pair
FROM lift_calculations
WHERE lift_score > 1.0  -- Only show positive associations
ORDER BY total_revenue DESC, lift_score DESC, both_purchase_count DESC


-- ============================================================================
-- VERIFICATION QUERIES
-- ============================================================================

-- Check Golden layer row counts
SELECT 'Sales_Summary' AS table_name, COUNT(*) AS row_count FROM Sales_Summary
UNION ALL
SELECT 'Top_Sales_Summary', COUNT(*) FROM Top_Sales_Summary
UNION ALL
SELECT 'Engagement_Summary', COUNT(*) FROM Engagement_Summary
UNION ALL
SELECT 'Conversion_Summary', COUNT(*) FROM Conversion_Summary
UNION ALL
SELECT 'Product_CoPurchase_Summary', COUNT(*) FROM Product_CoPurchase_Summary
ORDER BY table_name;

-- ============================================================================
-- BUSINESS INSIGHTS QUERIES
-- ============================================================================

-- Question 1: Which product should we promote?
-- Show top 5 products by total sales
SELECT 
    product_name,
    SUM(total_sales) AS total_revenue,
    SUM(order_count) AS total_orders,
    AVG(avg_order_value) AS avg_order_value
FROM Sales_Summary
GROUP BY product_name
ORDER BY total_revenue DESC


-- Question 2: What discount rate maximizes sales for top product?
-- Analyze discount vs sales for the top product
WITH top_product AS (
    SELECT product_name
    FROM Sales_Summary
    GROUP BY product_name
    ORDER BY SUM(total_sales) DESC
    LIMIT 1
)
SELECT 
    ss.product_name,
    ss.discount_rate,
    SUM(ss.total_sales) AS total_sales,
    SUM(ss.order_count) AS order_count,
    AVG(ss.avg_order_value) AS avg_order_value
FROM Sales_Summary ss
JOIN top_product tp ON ss.product_name = tp.product_name
GROUP BY ss.product_name,ss.discount_rate
ORDER BY ss.discount_rate;

-- Question 3: Which marketing channel should we prioritize?
-- Compare engagement and conversion across channels
SELECT 
    e.channel,
    SUM(e.total_events) AS total_events,
    SUM(e.unique_users) AS unique_users,
    AVG(e.click_rate) AS avg_click_rate,
    AVG(c.conversion_rate) AS avg_conversion_rate,
    SUM(c.total_amount) AS total_revenue
FROM Engagement_Summary e
LEFT JOIN Conversion_Summary c 
    ON e.date = c.date AND e.channel = c.channel
GROUP BY e.channel
ORDER BY avg_conversion_rate DESC;

-- Question 4: What products should we bundle in combos?
-- Show top co-purchase pairs with highest lift scores
SELECT 
    product_name,
    co_purchased_item,
    both_purchase_count AS times_purchased_together,
    lift_score,
    total_revenue,
    avg_revenue_per_pair,
    CASE 
        WHEN lift_score >= 3.0 THEN 'Very Strong'
        WHEN lift_score >= 2.0 THEN 'Strong'
        WHEN lift_score >= 1.5 THEN 'Moderate'
        ELSE 'Weak'
    END AS association_strength
FROM Product_CoPurchase_Summary
ORDER BY total_revenue DESC, avg_revenue_per_pair DESC , lift_score DESC


-- Age-based product preferences
SELECT 
    age_group,
    product_name,
    total_sales,
    order_count,
    rank
FROM Top_Sales_Summary
ORDER BY age_group, rank;