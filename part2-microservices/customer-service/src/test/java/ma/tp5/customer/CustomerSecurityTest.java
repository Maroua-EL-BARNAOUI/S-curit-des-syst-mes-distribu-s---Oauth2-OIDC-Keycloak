package ma.tp5.customer;

import java.util.List;
import java.util.Map;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@WebMvcTest(CustomerController.class)
@Import(SecurityConfiguration.class)
class CustomerSecurityTest {
    @Autowired
    private MockMvc mvc;

    @MockitoBean
    private CustomerRepository repository;

    @MockitoBean
    private JwtDecoder decoder;

    @Test
    void getWithoutTokenReturnsUnauthorized() throws Exception {
        mvc.perform(get("/customers")).andExpect(status().isUnauthorized());
    }

    @Test
    void postWithUserRoleReturnsForbidden() throws Exception {
        givenJwt("USER");
        mvc.perform(post("/customers")
                        .header("Authorization", "Bearer demo-jwt")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"name":"Démo", "email":"demo@example.test"}
                                """))
                .andExpect(status().isForbidden());
    }

    @Test
    void getWithAdminRoleReturnsOk() throws Exception {
        givenJwt("ADMIN");
        mvc.perform(get("/customers").header("Authorization", "Bearer demo-jwt"))
                .andExpect(status().isOk());
    }

    private void givenJwt(String role) {
        when(decoder.decode("demo-jwt")).thenReturn(Jwt.withTokenValue("demo-jwt")
                .header("alg", "RS256")
                .subject("test-subject")
                .claim("preferred_username", "test")
                .claim("realm_access", Map.of("roles", List.of(role)))
                .build());
    }
}
