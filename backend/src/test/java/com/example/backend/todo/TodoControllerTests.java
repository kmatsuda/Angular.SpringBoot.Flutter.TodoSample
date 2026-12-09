package com.example.backend.todo;

import com.example.backend.auth.AuthUser;
import com.example.backend.user.AppUser;
import com.example.backend.user.AppUserRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.MediaType;
import org.springframework.mail.javamail.JavaMailSender;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

import java.util.UUID;

import static org.hamcrest.Matchers.hasItem;
import static org.hamcrest.Matchers.hasSize;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.csrf;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.user;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
class TodoControllerTests {

    @Autowired
    MockMvc mvc;

    @Autowired
    AppUserRepository users;

    @MockitoBean
    JavaMailSender mailSender;

    AuthUser alice;
    AuthUser bob;

    @BeforeEach
    void setUp() {
        alice = createUser("alice");
        bob = createUser("bob");
    }

    private AuthUser createUser(String name) {
        AppUser user = new AppUser(name + "-" + UUID.randomUUID() + "@example.com");
        user.activate("{noop}password1");
        return new AuthUser(users.save(user));
    }

    @Test
    void crudFlow() throws Exception {
        String body = mvc.perform(post("/api/todos").with(user(alice)).with(csrf())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"title\":\"テスト\",\"description\":\"説明\"}"))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.title").value("テスト"))
                .andExpect(jsonPath("$.completed").value(false))
                .andExpect(jsonPath("$.user").doesNotExist())
                .andReturn().getResponse().getContentAsString();
        long id = Long.parseLong(body.replaceAll(".*\"id\":(\\d+).*", "$1"));

        mvc.perform(get("/api/todos/{id}", id).with(user(alice)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.description").value("説明"));

        mvc.perform(put("/api/todos/{id}", id).with(user(alice)).with(csrf())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"title\":\"更新後\",\"completed\":true}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.title").value("更新後"))
                .andExpect(jsonPath("$.completed").value(true));

        mvc.perform(delete("/api/todos/{id}", id).with(user(alice)).with(csrf()))
                .andExpect(status().isNoContent());

        mvc.perform(get("/api/todos/{id}", id).with(user(alice)))
                .andExpect(status().isNotFound());
    }

    @Test
    void validationError() throws Exception {
        mvc.perform(post("/api/todos").with(user(alice)).with(csrf())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"title\":\"\"}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.errors", hasItem("タイトルは必須です")));
    }

    @Test
    void otherUsersTodoIsInvisible() throws Exception {
        String body = mvc.perform(post("/api/todos").with(user(alice)).with(csrf())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"title\":\"alice の TODO\"}"))
                .andExpect(status().isCreated())
                .andReturn().getResponse().getContentAsString();
        long id = Long.parseLong(body.replaceAll(".*\"id\":(\\d+).*", "$1"));

        mvc.perform(get("/api/todos").with(user(bob)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$", hasSize(0)));
        mvc.perform(get("/api/todos/{id}", id).with(user(bob)))
                .andExpect(status().isNotFound());
        mvc.perform(put("/api/todos/{id}", id).with(user(bob)).with(csrf())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"title\":\"乗っ取り\"}"))
                .andExpect(status().isNotFound());
        mvc.perform(delete("/api/todos/{id}", id).with(user(bob)).with(csrf()))
                .andExpect(status().isNotFound());

        mvc.perform(get("/api/todos").with(user(alice)))
                .andExpect(jsonPath("$[0].title").value("alice の TODO"));
    }

    @Test
    void requiresSignIn() throws Exception {
        mvc.perform(get("/api/todos"))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void requiresCsrfToken() throws Exception {
        mvc.perform(post("/api/todos").with(user(alice))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"title\":\"CSRF なし\"}"))
                .andExpect(status().isForbidden());
    }
}
