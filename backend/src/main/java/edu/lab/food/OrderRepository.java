package edu.lab.food;
import java.util.*;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;

@Repository
public class OrderRepository {
  private final JdbcTemplate jdbc;
  private volatile boolean ready = false;

  public OrderRepository(JdbcTemplate jdbc) { this.jdbc = jdbc; }

  // Table is created lazily so the app still starts if MySQL is a few seconds late
  private void ensureTable() {
    if (!ready) {
      jdbc.execute("CREATE TABLE IF NOT EXISTS demo_orders (id BIGINT AUTO_INCREMENT PRIMARY KEY, " +
                   "order_id VARCHAR(40) NOT NULL, items TEXT, created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP)");
      ready = true;
    }
  }

  public void save(String orderId, String items) {
    ensureTable();
    jdbc.update("INSERT INTO demo_orders(order_id, items) VALUES (?, ?)", orderId, items);
  }

  public List<Map<String,Object>> findAll() {
    ensureTable();
    return jdbc.queryForList("SELECT order_id, items, created_at FROM demo_orders ORDER BY id DESC LIMIT 50");
  }
}
