package ma.tp5.customer;

import java.util.List;

import org.springframework.boot.CommandLineRunner;
import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.context.annotation.Bean;

@SpringBootApplication
public class CustomerServiceApplication {
    public static void main(String[] args) {
        SpringApplication.run(CustomerServiceApplication.class, args);
    }

    @Bean
    CommandLineRunner seedData(CustomerRepository repository) {
        return args -> repository.saveAll(List.of(
                new Customer("Salma Amrani", "salma@example.test"),
                new Customer("Yassine Benali", "yassine@example.test"),
                new Customer("Imane Idrissi", "imane@example.test")));
    }
}
