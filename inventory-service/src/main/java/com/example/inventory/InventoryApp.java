package com.example.inventory;

import org.flywaydb.core.Flyway;
import org.flywaydb.core.api.output.MigrateResult;

import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.ResultSet;
import java.sql.Statement;

/**
 * Demonstrates a service that owns the "inventory_*" tables in a shared QuestDB instance.
 * Uses a service-scoped Flyway schema history table ("inventory_flyway_history") so it
 * is fully independent of the other service running migrations against the same DB.
 */
public class InventoryApp {

    private static final String JDBC_URL = System.getenv().getOrDefault(
            "QUESTDB_URL", "jdbc:postgresql://localhost:8812/qdb");
    private static final String USER = System.getenv().getOrDefault("QUESTDB_USER", "admin");
    private static final String PASSWORD = System.getenv().getOrDefault("QUESTDB_PASSWORD", "quest");

    private static final String HISTORY_TABLE = "inventory_flyway_history";
    private static final String MIGRATIONS_LOCATION = "classpath:db/migration/inventory";
    private static final String BASELINE_VERSION = "0";

    public static void main(String[] args) throws Exception {
        System.out.println("=== inventory-service starting ===");

        Flyway flyway = Flyway.configure()
                .dataSource(JDBC_URL, USER, PASSWORD)
                .table(HISTORY_TABLE)
                .locations(MIGRATIONS_LOCATION)
                .cleanDisabled(true)
                .baselineOnMigrate(true)
                .baselineVersion(BASELINE_VERSION)
                .load();

        MigrateResult result = flyway.migrate();
        System.out.printf("inventory-service: applied %d migrations (success=%s)%n",
                result.migrationsExecuted, result.success);

        try (Connection conn = DriverManager.getConnection(JDBC_URL, USER, PASSWORD)) {
            printAllTables(conn);
            printHistory(conn, HISTORY_TABLE);
        }

        System.out.println("=== inventory-service done ===");
    }

    private static void printAllTables(Connection conn) throws Exception {
        System.out.println("\n-- all tables visible to inventory-service --");
        try (Statement st = conn.createStatement();
             ResultSet rs = st.executeQuery("show tables")) {
            while (rs.next()) {
                System.out.println("  " + rs.getString(1));
            }
        }
    }

    private static void printHistory(Connection conn, String table) throws Exception {
        System.out.printf("%n-- contents of %s --%n", table);
        String sql = "SELECT installed_rank, version, description, script, success FROM "
                + table + " ORDER BY installed_rank";
        try (Statement st = conn.createStatement();
             ResultSet rs = st.executeQuery(sql)) {
            while (rs.next()) {
                System.out.printf("  rank=%d  version=%s  desc=%s  script=%s  success=%s%n",
                        rs.getInt(1), rs.getString(2), rs.getString(3), rs.getString(4), rs.getString(5));
            }
        }
    }
}
