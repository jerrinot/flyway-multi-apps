CREATE TABLE IF NOT EXISTS orders_order (
    order_id   LONG,
    customer   SYMBOL,
    total      DOUBLE,
    placed_at  TIMESTAMP
) TIMESTAMP(placed_at) PARTITION BY DAY WAL;
