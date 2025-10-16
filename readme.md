# KFC Snowflake Data Warehouse

This repository provides SQL scripts for creating and managing a multi-layered data warehouse for a restaurant business (KFC) in Snowflake. The solution is organized using the **Bronze-Silver-Golden** data warehousing paradigm, supporting the ingestion, transformation, and analysis of data from multiple sales channels and marketing interactions.

---

## Data Warehouse Layers

### 1. Bronze Layer (`bronze.sql`)
- **Purpose:** Raw data ingestion, initial staging, and basic cleansing from CSV flat files.
- **Tables Created:**
  - POS Tables: Customer, Order, Order_Item
  - Product Tables: KFC_PRODUCT, KFC_COMBO
  - Third-Party Tables: UberEats, DoorDash (Customers, Orders, Order_Items)
  - Marketing/Interaction Tables: Email, SMS, AppPush Interactions
- **How it works:**
  - Defines schemas and table structures.
  - Provides instructions and SQL `COPY INTO` commands to load CSV data into Snowflake tables.
  - Includes verification queries to check row counts and sample the data.

### 2. Silver Layer (`silver.sql`)
- **Purpose:** Data integration, normalization, and unification for analytics.
- **What it does:**
  - Joins and cleans data from the Bronze layer.
  - Harmonizes customer, product, and transaction data from POS, UberEats, and DoorDash.
  - Generates intermediate views for consistent analytics (not shown here, but typically includes unified order, customer, and event tables).
  - Includes SQL queries for verification, such as counting customer source overlaps and order distributions by platform.
  - Prepares clean datasets for analytical aggregations.

### 3. Golden Layer (`golden.sql`)
- **Purpose:** Analytical modeling, business summaries, and actionable insights.
- **Tables/Views Created:**
  - `Sales_Summary`: Aggregates sales by product and discount rate.
  - `Top_Sales_Summary`: Ranks products by sales within different customer age groups.
  - `Engagement_Summary`: Tracks marketing channel engagement (events, unique users, click rates).
  - `Conversion_Summary`: Analyzes which channels drive conversions and revenue.
  - `Product_CoPurchase_Summary`: Identifies commonly co-purchased product pairs and calculates lift scores.
- **Analytical Queries:**
  - Identify top-performing products and optimal discount strategies.
  - Reveal customer preferences by age group.
  - Analyze marketing channel effectiveness for engagement and conversion.
  - Suggest product combinations for combo deals.

---

## How to Use

### 1. Set Up Snowflake Environment
- **Create and use the required warehouse**:
  - The Bronze script creates `KFC_wh` warehouse (size XSmall).
- **Execute `bronze.sql`** in the Snowflake Worksheet to:
  - Create the BRONZE schema and all base tables.
  - Set up file formats and stages for CSV import.
  - Load raw data using `COPY INTO` commands.
  - Verify table creation and data ingestion.

### 2. Prepare and Run Silver Layer
- **Execute `silver.sql`**:
  - Joins and normalizes ingested data.
  - Aggregates, cleans, and unifies disparate data sources into meaningful, analytics-ready datasets.
  - Use verification queries to check integration success.

### 3. Generate Analytical Insights
- **Execute `golden.sql`**:
  - Creates summary tables and views.
  - Loads them with aggregated, business-critical insights ready for BI dashboarding or ad-hoc business analysis.

---

## Example Business Questions Answered

- **What product should we promote? What discount should we apply?**
- **What are customer preferences by age group?**
- **Which marketing channel provides the best engagement and conversions?**
- **Which products are often bought together and should be bundled?**

---

## Notes

- CSVs must be uploaded to the defined stage in your Snowflake instance prior to running `bronze.sql`.
- All table and schema creation is idempotent where possible (via `IF NOT EXISTS`).
- The scripts are designed for repeatable runs, but certain `DROP SCHEMA ... CASCADE` commands in `bronze.sql` will clear existing Silver/Golden data.

---

## Quick Start

1. Upload all provided CSVs to `@BRONZE_STAGE`.
2. Run `bronze.sql` to stage data.
3. Run `silver.sql` to create unified datasets.
4. Run `golden.sql` to create analytics tables and generate business insights.

---

**Enjoy exploring your restaurant's data with Snowflake!**

