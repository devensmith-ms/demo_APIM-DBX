CREATE FUNCTION adv_mcp_demo.sales.store_count_by_region()
RETURNS STRING
LANGUAGE SQL
READS SQL DATA
COMMENT 'Synthetic config-once demo; count only the querying session user regions'
RETURN (
  SELECT to_json(array_sort(collect_list(named_struct('region', visible.region, 'store_count', visible.store_count))))
  FROM (
    SELECT s.region, count(*) AS store_count
    FROM adv_mcp_demo.sales.stores AS s
    WHERE EXISTS (
      SELECT 1 FROM adv_mcp_demo.security.user_region AS u
      WHERE u.user_email = lower(session_user()) AND u.region = s.region
    )
    GROUP BY s.region
  ) AS visible
);
