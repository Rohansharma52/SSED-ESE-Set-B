package edu.lab.food;
import java.util.Map;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

// Controlled test endpoints used only to demonstrate monitoring (Q2):
//  /api/test/slow  -> raises p95 latency above 1s to trigger the Grafana alert
//  /api/test/error -> returns HTTP 500 to populate the 5xx panel
@RestController
@RequestMapping("/api/test")
public class TestController {
  @GetMapping("/slow") public Map<String,Object> slow(@RequestParam(defaultValue = "1500") long ms) throws InterruptedException {
    Thread.sleep(Math.min(ms, 5000));
    return Map.of("sleptMs", ms);
  }
  @GetMapping("/error") public ResponseEntity<Map<String,String>> error() {
    return ResponseEntity.status(500).body(Map.of("error","simulated server error"));
  }
}
