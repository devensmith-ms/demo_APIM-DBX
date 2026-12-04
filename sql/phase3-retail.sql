CREATE CATALOG adv_mcp_demo MANAGED LOCATION '__PHASE3_CATALOG_ROOT__' COMMENT 'Synthetic Advantage MCP demo only';
-- phase3:statement
CREATE SCHEMA adv_mcp_demo.sales;
-- phase3:statement
CREATE SCHEMA adv_mcp_demo.finance;
-- phase3:statement
CREATE SCHEMA adv_mcp_demo.security;
-- phase3:statement
CREATE TABLE adv_mcp_demo.security.user_region (user_email STRING NOT NULL, region STRING NOT NULL) USING DELTA;
-- phase3:statement
INSERT INTO adv_mcp_demo.security.user_region VALUES
  (lower(:user_a), 'West'), (lower(:user_b), 'East'),
  (lower(:operator), 'West'), (lower(:operator), 'East'),
  (lower(:operator), 'Central'), (lower(:operator), 'South');
-- phase3:statement
CREATE FUNCTION adv_mcp_demo.security.allowed_region(row_region STRING)
RETURNS BOOLEAN
LANGUAGE SQL
READS SQL DATA
COMMENT 'Allow only explicit region mappings for the querying session identity'
RETURN EXISTS (
  SELECT 1 FROM adv_mcp_demo.security.user_region AS u
  WHERE u.user_email = lower(session_user()) AND u.region = row_region
);
-- phase3:statement
CREATE TABLE adv_mcp_demo.sales.stores USING DELTA AS
SELECT CAST(id + 1 AS INT) AS store_id,
       concat('Store ', lpad(CAST(id + 1 AS STRING), 3, '0')) AS store_name,
       element_at(array('West', 'East', 'Central', 'South'), CAST(id % 4 + 1 AS INT)) AS region
FROM range(40);
-- phase3:statement
CREATE TABLE adv_mcp_demo.sales.brands USING DELTA AS
SELECT CAST(id + 1 AS INT) AS brand_id,
       concat('Brand ', lpad(CAST(id + 1 AS STRING), 2, '0')) AS brand_name
FROM range(20);
-- phase3:statement
CREATE TABLE adv_mcp_demo.finance.brand_margin USING DELTA AS
SELECT brand_id, CAST(0.20 + (brand_id % 10) * 0.015 AS DECIMAL(5,3)) AS margin_rate
FROM adv_mcp_demo.sales.brands;
-- phase3:statement
CREATE TABLE adv_mcp_demo.sales.sales_daily (
  sale_id BIGINT NOT NULL,
  sale_date DATE NOT NULL,
  store_id INT NOT NULL,
  brand_id INT NOT NULL,
  region STRING NOT NULL,
  units INT NOT NULL,
  revenue DECIMAL(18,2) NOT NULL
) USING DELTA
WITH ROW FILTER adv_mcp_demo.security.allowed_region ON (region);
-- phase3:statement
INSERT INTO adv_mcp_demo.sales.sales_daily
SELECT id AS sale_id,
       date_add(DATE'2026-01-01', CAST(floor(id / 800) AS INT)) AS sale_date,
       CAST(id % 40 + 1 AS INT) AS store_id,
       CAST(floor(id / 40) % 20 + 1 AS INT) AS brand_id,
       element_at(array('West', 'East', 'Central', 'South'), CAST(id % 4 + 1 AS INT)) AS region,
       CAST(id % 9 + 1 AS INT) AS units,
       CAST((id % 9 + 1) * (8.00 + ((id * 17) % 9000) / 100.00) AS DECIMAL(18,2)) AS revenue
FROM range(50000);
-- phase3:statement
CREATE FUNCTION adv_mcp_demo.sales.top_brands_by_region(
  region STRING COMMENT 'One of West, East, Central, South; session permissions still apply',
  n INT COMMENT 'Number of brands, from 1 through 100'
)
RETURNS STRING
LANGUAGE SQL
READS SQL DATA
COMMENT 'Return JSON top brands by sales; never expands the session user region access'
RETURN CASE WHEN n IS NULL OR n < 1 OR n > 100 THEN raise_error('n must be between 1 and 100')
ELSE (
  SELECT to_json(array_sort(collect_list(named_struct('rank', t.rank, 'brand_id', t.brand_id, 'brand_name', t.brand_name, 'total_sales', t.total_sales))))
  FROM (
    SELECT b.brand_id, b.brand_name, sum(s.revenue) AS total_sales,
           row_number() OVER (ORDER BY sum(s.revenue) DESC, b.brand_id) AS rank
    FROM adv_mcp_demo.sales.sales_daily AS s
    JOIN adv_mcp_demo.sales.brands AS b ON b.brand_id = s.brand_id
    WHERE s.region = top_brands_by_region.region
      AND EXISTS (
        SELECT 1 FROM adv_mcp_demo.security.user_region AS u
        WHERE u.user_email = lower(session_user()) AND u.region = s.region
      )
    GROUP BY b.brand_id, b.brand_name
  ) AS t
  WHERE t.rank <= n
) END;
-- phase3:statement
CREATE FUNCTION adv_mcp_demo.sales.sales_summary(
  region STRING COMMENT 'One of West, East, Central, South; session permissions still apply'
)
RETURNS STRING
LANGUAGE SQL
READS SQL DATA
COMMENT 'Return JSON sales totals for rows visible to the querying session user'
RETURN (
  SELECT to_json(named_struct('region', sales_summary.region, 'row_count', count(*),
                             'total_sales', coalesce(sum(s.revenue), 0)))
  FROM adv_mcp_demo.sales.sales_daily AS s
  WHERE s.region = sales_summary.region
    AND EXISTS (
      SELECT 1 FROM adv_mcp_demo.security.user_region AS u
      WHERE u.user_email = lower(session_user()) AND u.region = s.region
    )
);
