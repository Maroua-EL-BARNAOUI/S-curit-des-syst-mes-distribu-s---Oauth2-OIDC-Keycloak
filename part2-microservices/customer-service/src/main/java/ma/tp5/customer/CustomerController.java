package ma.tp5.customer;

import java.net.URI;
import java.util.List;

import jakarta.validation.Valid;
import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import org.springframework.data.domain.Sort;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/customers")
class CustomerController {
    private final CustomerRepository repository;

    CustomerController(CustomerRepository repository) {
        this.repository = repository;
    }

    @GetMapping
    List<Customer> list() {
        return repository.findAll(Sort.by("id"));
    }

    @PostMapping
    ResponseEntity<Customer> create(@Valid @RequestBody CreateCustomer input) {
        Customer saved = repository.save(new Customer(input.name().trim(), input.email()));
        return ResponseEntity.created(URI.create("/customers/" + saved.getId())).body(saved);
    }

    @DeleteMapping("/{id}")
    ResponseEntity<Void> delete(@PathVariable Long id) {
        repository.deleteById(id);
        return ResponseEntity.noContent().build();
    }

    record CreateCustomer(
            @NotBlank @Size(max = 120) String name,
            @NotBlank @Email @Size(max = 180) String email) {
    }
}
