-- Enum
CREATE TYPE user_role AS ENUM ('admin', 'driver', 'customer');
CREATE TYPE login_status AS ENUM ('login', 'logout', 'banned');
CREATE TYPE vehicle_type_enum AS ENUM ('car', 'bike');
CREATE TYPE request_status AS ENUM ('pending', 'assigned', 'cancelled');
CREATE TYPE ride_status AS ENUM ('ongoing', 'completed', 'cancelled');

-- Users Table
CREATE TABLE users (
    id SERIAL PRIMARY KEY,
    role user_role NOT NULL,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- Admins Table
CREATE TABLE admins (
    id SERIAL PRIMARY KEY,
    user_id INT UNIQUE REFERENCES users(id),
    email VARCHAR(200) UNIQUE NOT NULL,
    password VARCHAR(200) NOT NULL,
    name VARCHAR(200) NOT NULL
);

--Drivers Table
CREATE TABLE drivers (
    id SERIAL PRIMARY KEY,
    user_id INT UNIQUE REFERENCES users(id),
    email VARCHAR(200) UNIQUE NOT NULL,
    password VARCHAR(200) NOT NULL,
    name VARCHAR(200) NOT NULL,
    status login_status DEFAULT 'logout',
    rating DECIMAL(3,2) DEFAULT 5.0,
    phone_number VARCHAR(20)
);

-- Customers Table
CREATE TABLE customers (
    id SERIAL PRIMARY KEY,
    user_id INT UNIQUE REFERENCES users(id),
    email VARCHAR(200) UNIQUE NOT NULL,
    password VARCHAR(200) NOT NULL,
    name VARCHAR(200) NOT NULL,
    status login_status DEFAULT 'logout',
    phone_number VARCHAR(20)
);

-- Vehicles Table
CREATE TABLE vehicles (
    id SERIAL PRIMARY KEY,
    driver_id INT NOT NULL REFERENCES drivers(id),
    vehicle_type vehicle_type_enum NOT NULL,
    brand VARCHAR(200),
    color VARCHAR(200),
    license VARCHAR(200) NOT NULL
);

-- Provinces Table
CREATE TABLE provinces (
    id SERIAL PRIMARY KEY,
    name VARCHAR(200)
);

-- Cities Table
CREATE TABLE cities (
    id SERIAL PRIMARY KEY,
    province_id INT REFERENCES provinces(id),
    name VARCHAR(200)
);

-- Districts Table
CREATE TABLE districts (
    id SERIAL PRIMARY KEY,
    city_id INT REFERENCES cities(id),
    name VARCHAR(200)
);

-- Subdistricts Table
CREATE TABLE subdistricts (
    id SERIAL PRIMARY KEY,
    district_id INT REFERENCES districts(id),
    name VARCHAR(200)
);

-- Locations Table
CREATE TABLE locations (
    id SERIAL PRIMARY KEY,
    subdistrict_id INT REFERENCES subdistricts(id),
    latitude DOUBLE PRECISION,
    longitude DOUBLE PRECISION,
    full_address TEXT
);

-- Ride Requests Table
CREATE TABLE ride_requests (
    id SERIAL PRIMARY KEY,
    customer_id INT REFERENCES customers(id),
    service_type vehicle_type_enum NOT NULL,
    pickup_location_id INT REFERENCES locations(id),
    destination_location_id INT REFERENCES locations(id),
    status request_status DEFAULT 'pending',
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- Rides Table
CREATE TABLE rides (
    id SERIAL PRIMARY KEY,
    request_id INT UNIQUE REFERENCES ride_requests(id),
    driver_id INT REFERENCES drivers(id),
    start_time TIMESTAMPTZ,
    end_time TIMESTAMPTZ,
    fare DECIMAL(10,2),
    status ride_status DEFAULT 'ongoing'
);

-- Locations Seed Data
-- Province
INSERT INTO provinces (id, name)
VALUES (1, 'Jawa Barat');

-- Cities
INSERT INTO cities (id, province_id, name) VALUES
(1, 1, 'Bandung'),
(2, 1, 'Depok'),
(3, 1, 'Bekasi');

-- Districts (3 per city)
INSERT INTO districts (id, city_id, name) VALUES
(1, 1, 'Coblong'),
(2, 1, 'Antapani'),
(3, 1, 'Cicendo'),

(4, 2, 'Beji'),
(5, 2, 'Cimanggis'),
(6, 2, 'Sukmajaya'),

(7, 3, 'Bekasi Selatan'),
(8, 3, 'Bekasi Timur'),
(9, 3, 'Jatiasih');

-- Subdistricts (1 per district)
INSERT INTO subdistricts (id, district_id, name)
SELECT id, id, 'Subdistrict ' || id
FROM districts;

-- Locations (1 location per subdistrict)
INSERT INTO locations (subdistrict_id, latitude, longitude, full_address)
SELECT id,
       0 - (random() * 1),                     -- random lat
       100 + (random() * 1),                   -- random lng
       'Alamat ' || id
FROM subdistricts;

-- Create 15 users with role=driver
INSERT INTO users (role)
SELECT 'driver'
FROM generate_series(1, 15);

-- Create drivers referencing those users
INSERT INTO drivers (user_id, email, password, name, status, rating, phone_number)
SELECT id,
       'driver' || id || '@mail.com',
       'password',
       'Driver ' || id,
       'login',
       4.0 + random(),
       '0812' || floor(random()*9000000)
FROM users
WHERE role = 'driver';

-- Vehicles (one per driver)
INSERT INTO vehicles (driver_id, vehicle_type, brand, color, license)
SELECT id,
       (CASE WHEN random() > 0.5 THEN 'bike' ELSE 'car' END)::vehicle_type_enum,
       'Honda',
       'Black',
       'B-' || id || '-XYZ'
FROM drivers;

-- 40 customers
INSERT INTO users (role)
SELECT 'customer'
FROM generate_series(1, 40);

INSERT INTO customers (user_id, email, password, name, status, phone_number)
SELECT id,
       'customer' || id || '@mail.com',
       'password',
       'Customer ' || id,
       'login',
       '0813' || floor(random()*9000000)
FROM users
WHERE role = 'customer';

-- Helper Function for Random Timestamp
CREATE OR REPLACE FUNCTION random_ts(month INT, year INT)
RETURNS TIMESTAMP AS $$
BEGIN
   RETURN make_timestamp(
       year, month,
       1 + floor(random()*28)::int,
       floor(random()*24)::int,
       floor(random()*60)::int,
       floor(random()*60)::int
   );
END;
$$ LANGUAGE plpgsql;

-- Rides Seed Data
CREATE OR REPLACE FUNCTION seed_month(month INT, year INT, total INT)
RETURNS VOID AS $$
DECLARE
    req_id INT;
    svc vehicle_type_enum;
    pickup_loc INT;
    dest_loc INT;
    start_ts TIMESTAMPTZ;
    end_ts TIMESTAMPTZ;
    chosen_driver INT;
BEGIN
    FOR i IN 1..total LOOP
        
        -- pick a random service type (bike or car)
        SELECT (CASE WHEN random() > 0.5 THEN 'bike' ELSE 'car' END)::vehicle_type_enum
        INTO svc;

        -- ensure pickup != destination
        SELECT id INTO pickup_loc FROM locations ORDER BY random() LIMIT 1;
        LOOP
            SELECT id INTO dest_loc FROM locations ORDER BY random() LIMIT 1;
            EXIT WHEN dest_loc <> pickup_loc;
        END LOOP;

        -- generate timestamps
        SELECT random_ts(month, year) INTO start_ts;
        SELECT random_ts(month, year) INTO end_ts;
        IF end_ts < start_ts THEN
            end_ts := start_ts + INTERVAL '5 minutes';
        END IF;

        -- insert request
        INSERT INTO ride_requests (
            customer_id, service_type, pickup_location_id, destination_location_id,
            status, created_at, updated_at
        )
        VALUES (
            (SELECT id FROM customers ORDER BY random() LIMIT 1),
            svc,
            pickup_loc,
            dest_loc,
            'assigned',
            start_ts,
            start_ts
        )
        RETURNING id INTO req_id;

        -- pick a matching driver (bike request → bike driver)
        SELECT d.id
        INTO chosen_driver
        FROM drivers d
		LEFT JOIN vehicles v
		ON v.driver_id = d.id
        WHERE v.vehicle_type = svc
        ORDER BY random()
        LIMIT 1;

        -- insert ride
        INSERT INTO rides (
            request_id, driver_id, start_time, end_time, fare, status
        )
        VALUES (
            req_id,
            chosen_driver,
            start_ts,
            end_ts,
            (10 + random() * 40)::numeric(10,2),
            'completed'
        );

    END LOOP;
END;
$$ LANGUAGE plpgsql;

SELECT seed_month(9, 2025, 70);  -- September
SELECT seed_month(10, 2025, 88); -- October
SELECT seed_month(11, 2025, 96); -- November
