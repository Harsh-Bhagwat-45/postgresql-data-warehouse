-- Before execution: replace C:/path/to/project/datasets with your actual dataset directory.
-- PostgreSQL server must have read access to these CSV files.

-- Create procedure to load Bronze layer

CREATE OR REPLACE PROCEDURE bronze.load_bronze()
LANGUAGE plpgsql
AS $$
DECLARE 
       start_time TIMESTAMPTZ ;
	   end_time TIMESTAMPTZ ;
	   batch_start_time TIMESTAMPTZ;
	   batch_end_time TIMESTAMPTZ ;
BEGIN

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

    COPY bronze.crm_customer_master
    FROM 'C:/path/to/project/datasets/source_sales/customer_master.csv'
    WITH (
    FORMAT CSV,
    HEADER TRUE,
    DELIMITER ','
    );

	end_time := clock_timestamp();
	
	RAISE NOTICE '>> Load Duration: % seconds',
	EXTRACT(EPOCH FROM (end_time - start_time));
	
	RAISE NOTICE '-------------';

	start_time := clock_timestamp();
	
	RAISE NOTICE 'Truncating Table: bronze.crm_product_master';
	TRUNCATE TABLE bronze.crm_product_master;
	
	RAISE NOTICE 'Inserting Data Into: bronze.crm_product_master';
	
	COPY bronze.crm_product_master
	FROM 'C:/path/to/project/datasets/source_sales/product_master.csv'
	WITH (
	    FORMAT CSV,
	    HEADER TRUE,
	    DELIMITER ','
	);
	
	end_time := clock_timestamp();
	
	RAISE NOTICE '>> Load Duration: % seconds',
	EXTRACT(EPOCH FROM (end_time - start_time));
	
	RAISE NOTICE '-------------';

	start_time := clock_timestamp();
	
	RAISE NOTICE 'Truncating Table: bronze.crm_sales_transactions';
	TRUNCATE TABLE bronze.crm_sales_transactions;
	
	RAISE NOTICE 'Inserting Data Into: bronze.crm_sales_transactions';
	
	COPY bronze.crm_sales_transactions
	FROM 'C:/path/to/project/datasets/source_sales/sales_transactions.csv'
	WITH (
	    FORMAT CSV,
	    HEADER TRUE,
	    DELIMITER ','
	);
	
	end_time := clock_timestamp();
	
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
	
	COPY bronze.customer_demographics
	FROM 'C:/path/to/project/datasets/source_operations/customer_demographics.csv'
	WITH (
	    FORMAT CSV,
	    HEADER TRUE,
	    DELIMITER ','
	);
	
	end_time := clock_timestamp();
	
	RAISE NOTICE '>> Load Duration: % seconds',
	EXTRACT(EPOCH FROM (end_time - start_time));
	
	RAISE NOTICE '-------------';

	start_time := clock_timestamp();
	
	RAISE NOTICE 'Truncating Table: bronze.customer_location';
	TRUNCATE TABLE bronze.customer_location;
	
	RAISE NOTICE 'Inserting Data Into: bronze.customer_location';
	
	COPY bronze.customer_location
	FROM 'C:/path/to/project/datasets/source_operations/customer_location.csv'
	WITH (
	    FORMAT CSV,
	    HEADER TRUE,
	    DELIMITER ','
	);
	
	end_time := clock_timestamp();
	
	RAISE NOTICE '>> Load Duration: % seconds',
	EXTRACT(EPOCH FROM (end_time - start_time));
	
	RAISE NOTICE '-------------';

	start_time := clock_timestamp();
	
	RAISE NOTICE 'Truncating Table: bronze.product_category';
	TRUNCATE TABLE bronze.product_category;
	
	RAISE NOTICE 'Inserting Data Into: bronze.product_category';
	
	COPY bronze.product_category
	FROM 'C:/path/to/project/datasets/source_operations/product_category.csv'
	WITH (
	    FORMAT CSV,
	    HEADER TRUE,
	    DELIMITER ','
	);
	
	end_time := clock_timestamp();
	
	RAISE NOTICE '>> Load Duration: % seconds',
	EXTRACT(EPOCH FROM (end_time - start_time));
	
	RAISE NOTICE '-------------';

	batch_end_time := clock_timestamp() ;
	
	RAISE NOTICE '==============================';
	RAISE NOTICE 'LOADING BRONZE LAYER IS COMPLETED';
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

CALL bronze.load_bronze();

-- Work Done
-- Created bronze.load_bronze() procedure.
-- Used TRUNCATE + COPY for loading.
-- Added load duration and error handling.
-- Called the procedure to load the Bronze layer.