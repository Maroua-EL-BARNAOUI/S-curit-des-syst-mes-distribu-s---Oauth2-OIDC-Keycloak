package ma.tp5.inventory;

import java.math.BigDecimal;
import java.util.List;

import org.springframework.boot.CommandLineRunner;
import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.context.annotation.Bean;

@SpringBootApplication
public class InventoryServiceApplication {
    public static void main(String[] args) {
        SpringApplication.run(InventoryServiceApplication.class, args);
    }

    @Bean
    CommandLineRunner seedData(ProductRepository repository) {
        return args -> repository.saveAll(List.of(
                new Product("Clavier compact", new BigDecimal("450.00")),
                new Product("Écran 24 pouces", new BigDecimal("1490.00")),
                new Product("Souris sans fil", new BigDecimal("210.00"))));
    }
}
