#!/usr/bin/env bash
# Demo: two independent services share one QuestDB instance and migrate themselves.
# Each service uses its own Flyway schema history table: no central migrator,
# no deployment-order coupling.

set -euo pipefail

cd "$(dirname "$0")"

reset=0
first_service=orders

while [ "$#" -gt 0 ]; do
    case "$1" in
        --reset)
            reset=1
            ;;
        --inventory-first)
            first_service=inventory
            ;;
        --orders-first)
            first_service=orders
            ;;
        --help|-h)
            echo "Usage: ./run.sh [--reset] [--orders-first|--inventory-first]"
            echo
            echo "  --reset            remove the demo QuestDB container and volumes before running"
            echo "  --orders-first     run orders-service first (default)"
            echo "  --inventory-first  run inventory-service first"
            exit 0
            ;;
        *)
            echo "Unknown argument: $1" >&2
            echo "Usage: ./run.sh [--reset] [--orders-first|--inventory-first]" >&2
            exit 2
            ;;
    esac
    shift
done

if [ "$first_service" = "orders" ]; then
    first_module=orders-service
    first_label=orders-service
    second_module=inventory-service
    second_label=inventory-service
else
    first_module=inventory-service
    first_label=inventory-service
    second_module=orders-service
    second_label=orders-service
fi

if [ "$reset" = "1" ]; then
    echo "==> Resetting demo QuestDB state"
    docker compose down -v --remove-orphans
fi

echo "==> Starting QuestDB"
docker compose up -d

echo "==> Waiting for QuestDB Postgres-wire port (8812) to accept connections"
for i in $(seq 1 60); do
    if (echo > /dev/tcp/127.0.0.1/8812) 2>/dev/null; then
        echo "    QuestDB is up."
        break
    fi
    sleep 1
    [ "$i" = "60" ] && { echo "QuestDB did not come up in 60s"; exit 1; }
done
# QuestDB needs a moment after the port opens before SQL works reliably
sleep 2

echo
echo "==> Building both services"
mvn -q -DskipTests package

echo
echo "######################################################################"
echo "# Run #1: $first_label migrates first"
echo "######################################################################"
mvn -q -pl "$first_module" exec:java

echo
echo "######################################################################"
echo "# Run #2: $second_label migrates second"
echo "# Note: it does NOT see the first service's migrations: its own history table is"
echo "#       distinct, and validation only checks that table."
echo "######################################################################"
mvn -q -pl "$second_module" exec:java

echo
echo "######################################################################"
echo "# Re-run $first_label: should be a no-op (0 migrations applied)"
echo "######################################################################"
mvn -q -pl "$first_module" exec:java

echo
echo "==> Demo complete."
echo "    To inspect QuestDB:    open http://localhost:9000"
echo "    To tear down:          docker compose down -v"
