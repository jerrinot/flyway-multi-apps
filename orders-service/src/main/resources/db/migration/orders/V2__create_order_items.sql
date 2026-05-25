CREATE TABLE IF NOT EXISTS orders_order_item (
    order_id   LONG,
    sku        SYMBOL,
    qty        INT,
    line_total DOUBLE,
    created_at TIMESTAMP
) TIMESTAMP(created_at) PARTITION BY DAY WAL;
