--  Bronze Layer — Step 1: Project Initialization

-- Step 1: Run CREATE DATABASE separately while connected to postgres.
CREATE DATABASE Datawarehouse;

-- Step 2: Connect to the datawarehouse database in pgAdmin,
-- then execute the schema statements below separately.
CREATE SCHEMA IF NOT EXISTS bronze;
CREATE SCHEMA IF NOT EXISTS silver;
CREATE SCHEMA IF NOT EXISTS gold;

-- Work Done
-- Created Datawarehouse database.
-- Created bronze, silver, and gold schemas.