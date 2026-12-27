-- Purpose: Load CSV files into Bronze tables.
-- Load Type: Full Load (TRUNCATE + COPY).
-- Input: Absolute dataset directory path without a trailing slash.
-- PostgreSQL must have permission to read the CSV files.

CREATE OR REPLACE PROCEDURE bronze.load_bronze(p_dataset_dir TEXT)
LANGUAGE plpgsql
AS $$
DECLARE 
       start_time TIMESTAMPTZ ;
       end_time TIMESTAMPTZ ;
       batch_start_time TIMESTAMPTZ;
       batch_end_time TIMESTAMPTZ ;
       loaded_rows BIGINT;
       total_loaded_rows BIGINT := 0;
BEGIN
    IF p_dataset_dir IS NULL OR p_dataset_dir = '' THEN
        RAISE EXCEPTION 'Dataset directory must not be empty';
    END IF;

    batch_start_time := clock_timestamp() ;
    
    RAISE NOTICE '=====================================';
    RAISE NOTICE 'Loading Bronze Layer...';
    RAISE NOTICE '=====================================';

    RAISE NOTICE '=====================================';
    RAISE NOTICE 'Loading CRM tables...';
    RAISE NOTICE '=====================================';
    
    start_time := clock_timestamp() ;

    RAISE NOTICE 'Truncating Table: bronze.crm_customer_master';
    TRUNCATE TABLE bronze.crm_customer_master;

    RAISE NOTICE 'Inserting Data Into: bronze.crm_customer_master';

    EXECUTE FORMAT(
        $copy$COPY bronze.crm_customer_master FROM %L
        WITH (FORMAT CSV, HEADER TRUE, DELIMITER ',')$copy$,
        p_dataset_dir || '/source_sales/customer_master.csv'
    );

    GET DIAGNOSTICS loaded_rows = ROW_COUNT;
    total_loaded_rows := total_loaded_rows + loaded_rows;
    end_time := clock_timestamp();
    RAISE NOTICE '>> Rows Loaded: %', loaded_rows;
    
    RAISE NOTICE '>> Load Duration: % seconds',
    EXTRACT(EPOCH FROM (end_time - start_time));
    
    RAISE NOTICE '-------------';

    start_time := clock_timestamp();
    
    RAISE NOTICE 'Truncating Table: bronze.crm_product_master';
    TRUNCATE TABLE bronze.crm_product_master;
    
    RAISE NOTICE 'Inserting Data Into: bronze.crm_product_master';
    
    EXECUTE FORMAT(
        $copy$COPY bronze.crm_product_master FROM %L
        WITH (FORMAT CSV, HEADER TRUE, DELIMITER ',')$copy$,
        p_dataset_dir || '/source_sales/product_master.csv'
    );

    GET DIAGNOSTICS loaded_rows = ROW_COUNT;
    total_loaded_rows := total_loaded_rows + loaded_rows;
    end_time := clock_timestamp();
    RAISE NOTICE '>> Rows Loaded: %', loaded_rows;
    
    RAISE NOTICE '>> Load Duration: % seconds',
    EXTRACT(EPOCH FROM (end_time - start_time));
    
    RAISE NOTICE '-------------';

    start_time := clock_timestamp();
    
    RAISE NOTICE 'Truncating Table: bronze.crm_sales_transactions';
    TRUNCATE TABLE bronze.crm_sales_transactions;
    
    RAISE NOTICE 'Inserting Data Into: bronze.crm_sales_transactions';
    
    EXECUTE FORMAT(
        $copy$COPY bronze.crm_sales_transactions FROM %L
        WITH (FORMAT CSV, HEADER TRUE, DELIMITER ',')$copy$,
        p_dataset_dir || '/source_sales/sales_transactions.csv'
    );

    GET DIAGNOSTICS loaded_rows = ROW_COUNT;
    total_loaded_rows := total_loaded_rows + loaded_rows;
    end_time := clock_timestamp();
    RAISE NOTICE '>> Rows Loaded: %', loaded_rows;
    
    RAISE NOTICE '>> Load Duration: % seconds',
    EXTRACT(EPOCH FROM (end_time - start_time));
    
    RAISE NOTICE '-------------';

    RAISE NOTICE '-------------------------------------';
    RAISE NOTICE 'LOADING ERP TABLES ';
    RAISE NOTICE '-------------------------------------';

    start_time := clock_timestamp();
    
    RAISE NOTICE 'Truncating Table: bronze.customer_demographics';
    TRUNCATE TABLE bronze.customer_demographics;
    
    RAISE NOTICE 'Inserting Data Into: bronze.customer_demographics';
    
    EXECUTE FORMAT(
        $copy$COPY bronze.customer_demographics FROM %L
        WITH (FORMAT CSV, HEADER TRUE, DELIMITER ',')$copy$,
        p_dataset_dir || '/source_operations/customer_demographics.csv'
    );

    GET DIAGNOSTICS loaded_rows = ROW_COUNT;
    total_loaded_rows := total_loaded_rows + loaded_rows;
    end_time := clock_timestamp();
    RAISE NOTICE '>> Rows Loaded: %', loaded_rows;
    
    RAISE NOTICE '>> Load Duration: % seconds',
    EXTRACT(EPOCH FROM (end_time - start_time));
    
    RAISE NOTICE '-------------';

    start_time := clock_timestamp();
    
    RAISE NOTICE 'Truncating Table: bronze.customer_location';
    TRUNCATE TABLE bronze.customer_location;
    
    RAISE NOTICE 'Inserting Data Into: bronze.customer_location';
    
    EXECUTE FORMAT(
        $copy$COPY bronze.customer_location FROM %L
        WITH (FORMAT CSV, HEADER TRUE, DELIMITER ',')$copy$,
        p_dataset_dir || '/source_operations/customer_location.csv'
    );

    GET DIAGNOSTICS loaded_rows = ROW_COUNT;
    total_loaded_rows := total_loaded_rows + loaded_rows;
    end_time := clock_timestamp();
    RAISE NOTICE '>> Rows Loaded: %', loaded_rows;
    
    RAISE NOTICE '>> Load Duration: % seconds',
    EXTRACT(EPOCH FROM (end_time - start_time));
    
    RAISE NOTICE '-------------';

    start_time := clock_timestamp();
    
    RAISE NOTICE 'Truncating Table: bronze.product_category';
    TRUNCATE TABLE bronze.product_category;
    
    RAISE NOTICE 'Inserting Data Into: bronze.product_category';
    
    EXECUTE FORMAT(
        $copy$COPY bronze.product_category FROM %L
        WITH (FORMAT CSV, HEADER TRUE, DELIMITER ',')$copy$,
        p_dataset_dir || '/source_operations/product_category.csv'
    );

    GET DIAGNOSTICS loaded_rows = ROW_COUNT;
    total_loaded_rows := total_loaded_rows + loaded_rows;
    end_time := clock_timestamp();
    RAISE NOTICE '>> Rows Loaded: %', loaded_rows;
    
    RAISE NOTICE '>> Load Duration: % seconds',
    EXTRACT(EPOCH FROM (end_time - start_time));
    
    RAISE NOTICE '-------------';

    batch_end_time := clock_timestamp() ;
    
    RAISE NOTICE '==============================';
    RAISE NOTICE 'LOADING BRONZE LAYER IS COMPLETED';
    RAISE NOTICE '>> Total Rows Loaded: %', total_loaded_rows;
    RAISE NOTICE '>> TOTAL LOAD DURATION: % seconds ',
    EXTRACT (EPOCH FROM (batch_end_time - batch_start_time));
    RAISE NOTICE '==============================';

 EXCEPTION
    WHEN OTHERS THEN
        RAISE NOTICE '=====================================';
        RAISE NOTICE 'ERROR OCCURRED WHILE LOADING BRONZE LAYER';
        RAISE NOTICE 'ERROR MESSAGE: %', SQLERRM;
        RAISE NOTICE 'ERROR STATE: %', SQLSTATE;
        RAISE;
        RAISE NOTICE '=====================================';

END;
$$;

-- Set your own absolute dataset directory (without a trailing slash):
-- CALL bronze.load_bronze('C:/path/to/project/datasets');

CALL bronze.load_bronze(
    'C:/Users/harsh/Data Engineer/postgresql-data-warehouse/datasets'
);

-- Work Done

-- Created a reusable Bronze load procedure using a dataset path parameter.
-- bronze.load_bronze(p_dataset_dir TEXT) procedure.
-- Used TRUNCATE + COPY for full data loading.
-- Used || to combine the dataset directory and CSV file path.
-- Used dollar quoting ($copy$) to define the SQL string.
-- Used FORMAT() and %L to build the COPY statement with the file path.
-- Used EXECUTE to run the generated SQL statement.
-- Used GET DIAGNOSTICS to capture the number of rows loaded.
-- Recorded individual and total row counts and load durations.
-- Used exception handling to catch and report loading errors.