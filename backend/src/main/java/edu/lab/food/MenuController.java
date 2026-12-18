package edu.lab.food;
import java.util.*;
import java.util.concurrent.CopyOnWriteArrayList;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api")
@CrossOrigin(origins = "*")
public class MenuController {
  private final OrderRepository orders;

  public MenuController(OrderRepository orders) { this.orders = orders; }

  private final List<Map<String,Object>> menu = new CopyOnWriteArrayList<>(List.of(
    Map.of("id",1,"name","Margherita Pizza","price",249),
    Map.of("id",2,"name","Veg Burger","price",129),
    Map.of("id",3,"name","Pasta Alfredo","price",199)));

  @GetMapping("/menu") public List<Map<String,Object>> menu() { return menu; }

  // Demo order is stored in MySQL so database connectivity and PVC persistence can be verified
  @PostMapping("/orders") public ResponseEntity<Map<String,Object>> order(@RequestBody Map<String,Object> body) {
    Object items = body.getOrDefault("items", List.of());
    String orderId = "FOOD-" + System.currentTimeMillis();
    orders.save(orderId, String.valueOf(items));
    return ResponseEntity.status(201).body(Map.of("message","Demo order received","orderId",orderId,"items",items,"storedInDb",true));
  }

  @GetMapping("/orders") public List<Map<String,Object>> listOrders() { return orders.findAll(); }

  @GetMapping("/health") public Map<String,String> health() { return Map.of("status","ok"); }
}

@RestController
class HealthController {
  // Used by the Kubernetes liveness and readiness probes
  @GetMapping("/health") public Map<String,String> health() { return Map.of("status","ok"); }
}
