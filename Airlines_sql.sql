
CREATE DATABASE airline_analysis;
USE airline_analysis;

## PHASE 1

CREATE TABLE flights (
    year INT,
    month INT,
    day INT,
    day_of_week INT,

    airline VARCHAR(10),
    flight_number INT,
    tail_number VARCHAR(10),

    origin_airport VARCHAR(10),
    destination_airport VARCHAR(10),

    scheduled_departure INT,
    departure_time INT,
    departure_delay INT,

    taxi_out INT,
    wheels_off INT,

    scheduled_time INT,
    elapsed_time INT,
    air_time INT,
    distance INT,

    wheels_on INT,
    taxi_in INT,

    scheduled_arrival INT,
    arrival_time INT,
    arrival_delay INT,

    diverted INT,
    cancelled INT,
    cancellation_reason VARCHAR(5),

    air_system_delay INT,
    security_delay INT,
    airline_delay INT,
    late_aircraft_delay INT,
    weather_delay INT
);

DESCRIBE flights;


SET GLOBAL local_infile = 1;
SHOW VARIABLES LIKE 'local_infile';

LOAD DATA LOCAL INFILE 'C:/DATA SCIENCE ASSIGNMENTS/INNOVEXIS_Intern Projects/Projects of intern/Airline/flights.csv'
INTO TABLE flights
FIELDS TERMINATED BY ','
ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS;

## Create table airports

 CREATE TABLE airports (
    IATA_CODE VARCHAR(10) PRIMARY KEY,
    AIRPORT VARCHAR(255),
    CITY VARCHAR(100),
    STATE VARCHAR(100),
    COUNTRY VARCHAR(100),
    LATITUDE DECIMAL(10,6),
    LONGITUDE DECIMAL(10,6)
);

select count(*) from airports;

## Create airlines table

CREATE TABLE airlines (
    IATA_CODE VARCHAR(10) PRIMARY KEY,
    AIRLINE VARCHAR(255)
);

select count(*) from airlines;


## Initial data verification queries
#1. row count
SELECT COUNT(*) FROM flights;

#2.null values
SELECT COUNT(*) 
FROM flights
WHERE departure_delay IS NULL;

#3. cancelled flights
SELECT cancelled, COUNT(*) 
FROM flights
GROUP BY cancelled;

#4.average delay
SELECT AVG(arrival_delay) 
FROM flights
WHERE cancelled = 0;

## DATA CLEANING PLAN
#Remove Cancelled Flights for Delay Analysis
SELECT * 
FROM flights
WHERE cancelled = 0;

#Handle Null Delays
UPDATE flights
SET departure_delay = 0
WHERE departure_delay IS NULL;

## PHASE 2-EDA
SELECT 
    COUNT(*) AS total_flights,
    SUM(cancelled) AS total_cancelled,
    ROUND(SUM(cancelled)/COUNT(*)*100,2) AS cancellation_rate_percentage
FROM flights;


## Time & date handling

SET GLOBAL wait_timeout = 28800;
SET GLOBAL interactive_timeout = 28800;

ALTER TABLE flights
ADD COLUMN flight_date DATE 
GENERATED ALWAYS AS (
    STR_TO_DATE(CONCAT(year,'-',month,'-',day),'%Y-%m-%d')
) STORED;

select count(*),flight_date from flights
group by flight_date;


# Convert HHMM to Proper TIME
# a)scheduled_departure_time
ALTER TABLE flights
ADD COLUMN scheduled_departure_time TIME
generated always as (
STR_TO_DATE(
    LPAD(scheduled_departure,4,'0'),
    '%H%i')
)stored;
select  scheduled_departure_time from flights;

# b)departure_time_clean
ALTER TABLE flights
ADD COLUMN departure_time_clean TIME
GENERATED ALWAYS AS (
    STR_TO_DATE(LPAD(departure_time,4,'0'), '%H%i')
) STORED;


ALTER TABLE flights
ADD COLUMN departure_time_clean TIME
GENERATED ALWAYS AS (
    STR_TO_DATE(
        LPAD(
            CASE 
                WHEN departure_time = 2400 THEN 0
                ELSE departure_time
            END
        ,4,'0'),
    '%H%i')
) STORED;

# c)Arrival time
ALTER TABLE flights
ADD COLUMN arrival_time_clean TIME
GENERATED ALWAYS AS (
    STR_TO_DATE(
        LPAD(
            CASE 
                WHEN arrival_time = 2400 THEN 0
                ELSE arrival_time
            END
        ,4,'0'),
    '%H%i')
) STORED;

# d) Wheels off time
ALTER TABLE flights
ADD COLUMN wheels_off_clean TIME
GENERATED ALWAYS AS (
    STR_TO_DATE(
        LPAD(
            CASE 
                WHEN wheels_off = 2400 THEN 0
                ELSE wheels_off
            END
        ,4,'0'),
    '%H%i')
) STORED;

select wheels_off_clean from flights;

# e) Wheels on time
ALTER TABLE flights
ADD COLUMN wheels_on_clean TIME
GENERATED ALWAYS AS (
    STR_TO_DATE(
        LPAD(
            CASE 
                WHEN wheels_on = 2400 THEN 0
                ELSE wheels_on
            END
        ,4,'0'),
    '%H%i')
) STORED;

select wheels_on_clean from flights;

# f) Scheduled Arrival Time
ALTER TABLE flights
ADD COLUMN scheduled_arrival_clean TIME
GENERATED ALWAYS AS (
    STR_TO_DATE(
        LPAD(
            CASE 
                WHEN scheduled_arrival = 2400 THEN 0
                ELSE scheduled_arrival
            END
        ,4,'0'),
    '%H%i')
) STORED;

# Full date time column
ALTER TABLE flights
ADD COLUMN scheduled_departure_datetime DATETIME
generated always as (TIMESTAMP(flight_date, scheduled_departure_time)
)stored;

select scheduled_departure_datetime from flights;


## Missing Values Handling
SELECT 
    SUM(departure_delay IS NULL) AS dep_delay_nulls,
    SUM(arrival_delay IS NULL) AS arr_delay_nulls
FROM flights;

#logical cleaning
UPDATE flights
SET departure_delay = 0
WHERE departure_delay IS NULL
AND cancelled = 0;

UPDATE flights
SET arrival_delay = 0
WHERE arrival_delay IS NULL
AND cancelled = 0;

## Cancellation reason description

ALTER TABLE flights
ADD COLUMN cancellation_reason_desc VARCHAR(50)
generated always as(

CASE cancellation_reason
    WHEN 'A' THEN 'Airline Issue'
    WHEN 'B' THEN 'Weather'
    WHEN 'C' THEN 'Air System'
    WHEN 'D' THEN 'Security'
    ELSE 'Not Cancelled'
END)
stored;

## Data Enrichment – Delay Category
ALTER TABLE flights
ADD COLUMN delay_category VARCHAR(30)
generated always as(
CASE
    WHEN arrival_delay <= 0 THEN 'On Time'
    WHEN arrival_delay BETWEEN 1 AND 15 THEN 'Minor Delay'
    WHEN arrival_delay BETWEEN 16 AND 60 THEN 'Moderate Delay'
    ELSE 'Severe Delay'
END)stored;

## Integration
CREATE OR REPLACE VIEW flight_analysis_view AS
SELECT 
    f.*,

    -- Airline Name
    al.AIRLINE AS airline_name,

    -- Origin Airport Details
    ao.AIRPORT AS origin_airport_name,
    ao.CITY AS origin_city,
    ao.STATE AS origin_state,
    ao.COUNTRY AS origin_country,
    ao.LATITUDE AS origin_latitude,
    ao.LONGITUDE AS origin_longitude,

    -- Destination Airport Details
    ad.AIRPORT AS destination_airport_name,
    ad.CITY AS destination_city,
    ad.STATE AS destination_state,
    ad.COUNTRY AS destination_country,
    ad.LATITUDE AS destination_latitude,
    ad.LONGITUDE AS destination_longitude

FROM flights f

LEFT JOIN airlines al
    ON f.airline = al.IATA_CODE

LEFT JOIN airports ao
    ON f.origin_airport = ao.IATA_CODE

LEFT JOIN airports ad
    ON f.destination_airport = ad.IATA_CODE;
    
    SELECT * 
FROM flight_analysis_view
LIMIT 10;

 
## creating indexes

CREATE INDEX idx_flights_airline ON flights(airline);
CREATE INDEX idx_flights_origin ON flights(origin_airport);
CREATE INDEX idx_flights_destination ON flights(destination_airport);

## PHASE 3 (EDA & KPI (SQL)
# Overall Flight Volume & Cancellations
# 1.Total Flights
SELECT COUNT(*) AS total_flights
FROM flight_analysis_view;

# 2.Total Cancelled Flights
SELECT COUNT(*) AS total_cancelled
FROM flight_analysis_view
WHERE cancelled = 1;

# 3.Cancellation Rate (%)
SELECT 
    COUNT(*) AS total_flights,
    SUM(cancelled) AS total_cancelled,
    ROUND(SUM(cancelled) * 100.0 / COUNT(*), 2) AS cancellation_rate_percent
FROM flight_analysis_view;

# 4. Cancellations by Reason
SELECT 
    cancellation_reason,
    COUNT(*) AS total_cancelled
FROM flight_analysis_view
WHERE cancelled = 1
GROUP BY cancellation_reason
ORDER BY total_cancelled DESC;

# 5.Total Diversions
SELECT COUNT(*) AS total_diverted
FROM flight_analysis_view
WHERE diverted = 1;

## Basic Delay Statistics
# Average, Min, Max Arrival Delay
SELECT 
    AVG(arrival_delay) AS avg_arrival_delay,
    MIN(arrival_delay) AS min_arrival_delay,
    MAX(arrival_delay) AS max_arrival_delay
FROM flight_analysis_view
WHERE cancelled = 0;

# Average Departure Delay
SELECT 
    AVG(departure_delay) AS avg_departure_delay,
    MIN(departure_delay) AS min_departure_delay,
    MAX(departure_delay) AS max_departure_delay
FROM flight_analysis_view
WHERE cancelled = 0;

# Median Arrival Delay
SELECT 
    PERCENTILE_CONT(0.5) 
    WITHIN GROUP by (ORDER BY arrival_delay) 
    OVER () AS median_arrival_delay
FROM flight_analysis_view
WHERE cancelled = 0
LIMIT 1;
#--
SELECT AVG(arrival_delay) AS median_arrival_delay
FROM (
    SELECT arrival_delay,
           ROW_NUMBER() OVER (ORDER BY arrival_delay) AS row_num,
           COUNT(*) OVER () AS total_rows
    FROM flight_analysis_view
    WHERE cancelled = 0
) AS sub
WHERE row_num IN (
    FLOOR((total_rows + 1) / 2),
    FLOOR((total_rows + 2) / 2)
);

## Distribution of Delay Types
# Contribution of Each Delay Type
SELECT 
    SUM(AIR_SYSTEM_DELAY)      AS total_air_system_delay,
    SUM(SECURITY_DELAY)        AS total_security_delay,
    SUM(AIRLINE_DELAY)         AS total_airline_delay,
    SUM(LATE_AIRCRAFT_DELAY)   AS total_late_aircraft_delay,
    SUM(WEATHER_DELAY)         AS total_weather_delay
FROM flight_analysis_view
WHERE cancelled = 0
AND arrival_delay > 0;

# Percentage Contribution of Each Delay Type
SELECT 
    ROUND(SUM(AIR_SYSTEM_DELAY) * 100 / SUM(arrival_delay), 2) AS air_system_pct,
    ROUND(SUM(SECURITY_DELAY) * 100 / SUM(arrival_delay), 2) AS security_pct,
    ROUND(SUM(AIRLINE_DELAY) * 100 / SUM(arrival_delay), 2) AS airline_pct,
    ROUND(SUM(LATE_AIRCRAFT_DELAY) * 100 / SUM(arrival_delay), 2) AS late_aircraft_pct,
    ROUND(SUM(WEATHER_DELAY) * 100 / SUM(arrival_delay), 2) AS weather_pct
FROM flight_analysis_view
WHERE cancelled = 0
AND arrival_delay > 0;

#Ranked Distribution

SELECT 
    'Air System' AS delay_type,
    SUM(AIR_SYSTEM_DELAY) AS total_minutes
FROM flight_analysis_view
WHERE cancelled = 0

UNION ALL

SELECT 
    'Security',
    SUM(SECURITY_DELAY)
FROM flight_analysis_view
WHERE cancelled = 0

UNION ALL

SELECT 
    'Airline',
    SUM(AIRLINE_DELAY)
FROM flight_analysis_view
WHERE cancelled = 0

UNION ALL

SELECT 
    'Late Aircraft',
    SUM(LATE_AIRCRAFT_DELAY)
FROM flight_analysis_view
WHERE cancelled = 0

UNION ALL

SELECT 
    'Weather',
    SUM(WEATHER_DELAY)
FROM flight_analysis_view
WHERE cancelled = 0

ORDER BY total_minutes DESC;


## KPI DEFINITIONS
# 1. On-Time Performance (OTP) Rate
SELECT 
    ROUND(
        SUM(CASE WHEN arrival_delay <= 15 AND cancelled = 0 THEN 1 ELSE 0 END)
        * 100.0 / 
        SUM(CASE WHEN cancelled = 0 THEN 1 ELSE 0 END)
    ,2) AS otp_rate_percent
FROM flight_analysis_view;

# 2.Average Arrival Delay
SELECT 
    ROUND(AVG(arrival_delay),2) AS avg_arrival_delay
FROM flight_analysis_view
WHERE cancelled = 0;

#3. Cancellation Rate
SELECT 
    ROUND(SUM(cancelled) * 100.0 / COUNT(*),2) AS cancellation_rate_percent
FROM flight_analysis_view;


## KPI Breakdown Analysis
#By Airline
SELECT 
    airline_name,
    COUNT(*) AS total_flights,
    ROUND(AVG(arrival_delay),2) AS avg_arrival_delay,
    ROUND(SUM(cancelled)*100.0/COUNT(*),2) AS cancellation_rate,
    ROUND(
        SUM(CASE WHEN arrival_delay <= 15 AND cancelled=0 THEN 1 ELSE 0 END)
        *100.0 /
        SUM(CASE WHEN cancelled=0 THEN 1 ELSE 0 END)
    ,2) AS otp_rate
FROM flight_analysis_view
GROUP BY airline_name
ORDER BY total_flights DESC;

# By Origin Airport
SELECT 
    origin_airport_name,
    COUNT(*) AS total_flights,
    ROUND(AVG(arrival_delay),2) AS avg_arrival_delay
FROM flight_analysis_view
WHERE cancelled = 0
GROUP BY origin_airport_name
ORDER BY total_flights DESC;

# By Month
SELECT 
    month,
    COUNT(*) AS total_flights,
    ROUND(AVG(arrival_delay),2) AS avg_arrival_delay,
    ROUND(SUM(cancelled)*100.0/COUNT(*),2) AS cancellation_rate
FROM flight_analysis_view
GROUP BY month
ORDER BY month;

# By Day of Week
SELECT 
    day_of_week,
    COUNT(*) AS total_flights,
    ROUND(AVG(arrival_delay),2) AS avg_arrival_delay
FROM flight_analysis_view
GROUP BY day_of_week
ORDER BY day_of_week;

# By Time of Day (Using Clean Time Column)
SELECT 
    HOUR(departure_time_clean) AS departure_hour,
    COUNT(*) AS total_flights,
    ROUND(AVG(arrival_delay),2) AS avg_arrival_delay
FROM flight_analysis_view
WHERE cancelled = 0
GROUP BY departure_hour
ORDER BY departure_hour;

