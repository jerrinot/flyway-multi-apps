CREATE TABLE IF NOT EXISTS inventory_warehouse (
    warehouse  SYMBOL,
    region     SYMBOL,
    capacity   INT,
    created_at TIMESTAMP
) TIMESTAMP(created_at) PARTITION BY DAY WAL;
