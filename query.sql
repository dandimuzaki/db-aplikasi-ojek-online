-- Total order setiap bulan
SELECT
    TO_CHAR(DATE_TRUNC('month', start_time), 'YYYY-MM') AS "Bulan",
    COUNT(*) AS "Total Order"
FROM rides
WHERE status = 'completed'
GROUP BY
    DATE_TRUNC('month', start_time)
ORDER BY
    "Bulan" ASC;

-- Nama customer yang paling sering melakukan order tiap bulan
WITH monthly_orders AS (
    SELECT
        DATE_TRUNC('month', rr.created_at) AS bulan,
        c.id AS customer_id,
        c.name AS customer_name,
        COUNT(rr.id) AS total_order,
        RANK() OVER (
            PARTITION BY DATE_TRUNC('month', rr.created_at)
            ORDER BY COUNT(rr.id) DESC
        ) AS rank_in_month
    FROM ride_requests rr
    JOIN customers c ON rr.customer_id = c.id
    GROUP BY bulan, c.id, c.name
)
SELECT
    TO_CHAR(bulan, 'YYYY-MM') AS "Bulan",
    customer_name AS "Nama Customer",
    total_order AS "Total Order"
FROM monthly_orders
WHERE rank_in_month = 1
ORDER BY bulan;

-- Daerah yang memiliki jumlah order terbanyak
SELECT
	d.name AS "Nama Daerah",
	COUNT(rr.id) AS "Total Order"
FROM ride_requests rr
LEFT JOIN locations AS l
ON rr.pickup_location_id = l.id
LEFT JOIN subdistricts AS sd
ON l.subdistrict_id = sd.id
LEFT JOIN districts AS d
ON sd.district_id = d.id
GROUP BY d.name
ORDER BY COUNT(rr.id) DESC;

-- Waktu kapan saja order ramai dan sepi
SELECT
	TO_CHAR(DATE_TRUNC('hour', created_at), 'HH-MI') AS "Jam",
	COUNT(id) AS "Total Order"
FROM ride_requests
GROUP BY "Jam"
ORDER BY "Total Order" DESC;

-- Jumlah customer yang sedang login dan logout
SELECT
	status AS "Status",
	COUNT(id) AS "Jumlah Customer"
FROM customers
GROUP BY status
ORDER BY status;

-- Daftar driver paling rajin setiap bulan
WITH monthly_orders AS (
    SELECT
        DATE_TRUNC('month', r.start_time) AS bulan,
        d.id AS driver_id,
        d.name AS driver_name,
        COUNT(r.id) AS total_order,
        RANK() OVER (
            PARTITION BY DATE_TRUNC('month', r.start_time)
            ORDER BY COUNT(r.id) DESC
        ) AS rank_in_month
    FROM rides r
    JOIN drivers d ON r.driver_id = d.id
	WHERE r.status = 'completed'
    GROUP BY bulan, d.id, d.name
)
SELECT
    TO_CHAR(bulan, 'YYYY-MM') AS "Bulan",
    driver_name AS "Nama Driver",
    total_order AS "Total Order"
FROM monthly_orders
WHERE rank_in_month = 1
ORDER BY bulan;