CREATE TABLE IF NOT EXISTS inventory_stock (
    sku        SYMBOL,
    warehouse  SYMBOL,
    on_hand    INT,
    updated_at TIMESTAMP
) TIMESTAMP(updated_at) PARTITION BY DAY WAL;
