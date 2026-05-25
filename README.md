# flyway-multi-apps

Customer-facing demo for running **service-owned Flyway migrations against one shared QuestDB instance**.

QuestDB does not provide PostgreSQL-style schemas. All tables live in one namespace, so the practical isolation boundary is:

- service-owned table names, for example `orders_*` and `inventory_*`
- one Flyway migration location per service
- one Flyway schema history table per service

This lets each service migrate only the QuestDB tables it owns during startup. There is no central migration service and no deployment-order dependency between independent services.

## Layout

```text
flyway-multi-apps/
|-- docker-compose.yml          # QuestDB
|-- orders-service/             # owns orders_* tables
|   `-- src/main/resources/db/migration/orders/
|       |-- V1__create_orders.sql
|       `-- V2__create_order_items.sql
`-- inventory-service/          # owns inventory_* tables
    `-- src/main/resources/db/migration/inventory/
        |-- V1__create_inventory.sql
        `-- V2__create_warehouses.sql
```

Each service configures Flyway with its own history table and migration location:

```java
Flyway.configure()
    .dataSource(JDBC_URL, USER, PASSWORD)
    .table("orders_flyway_history")
    .locations("classpath:db/migration/orders")
    .cleanDisabled(true)
    .baselineOnMigrate(true)
    .baselineVersion("0")
    .load()
    .migrate();
```

`baselineOnMigrate(true)` is defensive for services introduced into an already-populated QuestDB instance. `baselineVersion("0")` is important with that setting: if Flyway creates a baseline marker, it excludes migrations up to and including the baseline version, so the default baseline version `1` would skip `V1__...`.

## Prerequisites

- Java 17+
- Maven 3.9+
- Docker
- Network access to Maven Central, or the dependencies already present in the local Maven cache

The demo uses `org.flywaydb:flyway-core` and `org.questdb:flyway-database-questdb` from Maven Central. The root `pom.xml` pins a compatible pair.

## Run

For a deterministic fresh run:

```bash
./run.sh --reset
```

To prove the opposite deployment order:

```bash
./run.sh --reset --inventory-first
```

For a normal run against the existing demo container:

```bash
./run.sh
```

The script:

1. Starts QuestDB through Docker Compose.
2. Builds both services.
3. Runs the first service, which creates its owned application tables and Flyway history table.
4. Runs the second service, which creates its owned application tables and Flyway history table.
5. Re-runs the first service to show that a service restart is idempotent.

Open the QuestDB web console at <http://localhost:9000> and run:

```sql
show tables;
```

You should see both services' application tables and both Flyway history tables in the same QuestDB namespace.

To tear down the demo:

```bash
docker compose down -v
```

## Expected Output

After a fresh `./run.sh --reset`, `inventory-service` runs second. It can see the whole QuestDB namespace, but it tracks only its own migrations:

```text
-- all tables visible to inventory-service --
  inventory_flyway_history
  inventory_stock
  inventory_warehouse
  orders_flyway_history
  orders_order
  orders_order_item

-- contents of inventory_flyway_history --
  rank=1  version=1  desc=create inventory   script=V1__create_inventory.sql   success=t
  rank=2  version=2  desc=create warehouses  script=V2__create_warehouses.sql  success=t
```

Both `V1` and `V2` run for `inventory-service` even though `orders-service` has already migrated its own tables.

## What This Demonstrates

- **Independent startup migrations.** Each service runs Flyway during startup for the tables it owns.
- **No central migrator.** The services do not share one global Flyway history table.
- **No deployment-order dependency.** Either service can run first.
- **Idempotent restarts.** Re-running a service applies zero new migrations once its history table is current.

## Production Notes

1. **QuestDB has one namespace, not PostgreSQL-style schemas.** Use disjoint table-name prefixes or another naming convention for ownership boundaries.
2. **Use a unique Flyway history table per service.** `orders_flyway_history` and `inventory_flyway_history` are separate audit trails.
3. **If using `baselineOnMigrate(true)`, also set `baselineVersion("0")`.** This avoids accidentally skipping `V1` if Flyway has to baseline an already-populated QuestDB instance.
4. **Disable `clean`.** `flyway clean` is destructive in a shared QuestDB namespace. This demo sets `cleanDisabled(true)`.
5. **Run migrations from one replica per service.** The QuestDB Flyway connector does not provide a cross-process migration lock, so concurrent replicas of the same service can race the same migration.
6. **Keep QuestDB migrations small and restart-safe.** QuestDB DDL is not transactional in the PostgreSQL sense. Prefer small migrations and idempotent DDL such as `CREATE TABLE IF NOT EXISTS`.
7. **Ownership is by convention unless enforced elsewhere.** Flyway will not stop one service from changing another service's table if the migration script does that.

## References

- [QuestDB schema design: single database model and table prefixes](https://questdb.com/docs/guides/schema-design-essentials/)
- [Flyway table setting](https://documentation.red-gate.com/fd/flyway-table-setting-277579042.html)
- [Flyway baselineOnMigrate setting](https://documentation.red-gate.com/fd/flyway-baseline-on-migrate-setting-277578974.html)
- [Flyway baselineVersion setting](https://documentation.red-gate.com/fd/flyway-baseline-version-setting-277578975.html)
- [Maven Central org.questdb artifacts](https://repo1.maven.org/maven2/org/questdb/)
