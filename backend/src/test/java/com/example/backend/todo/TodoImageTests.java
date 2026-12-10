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
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.contains;
import static org.hamcrest.Matchers.hasSize;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.csrf;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.user;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.multipart;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
class TodoImageTests {

    /** JPEG の先頭（中身の判定に使う部分だけ） */
    static final byte[] JPEG = {(byte) 0xFF, (byte) 0xD8, (byte) 0xFF, (byte) 0xE0, 0, 0x10, 'J', 'F', 'I', 'F'};
    static final byte[] PNG = {(byte) 0x89, 'P', 'N', 'G', 0x0D, 0x0A, 0x1A, 0x0A, 0, 0};

    @Autowired
    MockMvc mvc;

    @Autowired
    AppUserRepository users;

    @Autowired
    TodoImageRepository images;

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

    private long createTodo(AuthUser owner) throws Exception {
        String body = mvc.perform(post("/api/todos").with(user(owner)).with(csrf())
                        .contentType(MediaType.APPLICATION_JSON).content("{\"title\":\"画像付き\"}"))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.imageIds", hasSize(0)))
                .andReturn().getResponse().getContentAsString();
        return Long.parseLong(body.replaceAll(".*\"id\":(\\d+).*", "$1"));
    }

    private long upload(AuthUser owner, long todoId, byte[] data) throws Exception {
        String body = mvc.perform(multipart("/api/todos/{id}/images", todoId)
                        .file(new MockMultipartFile("file", "photo.jpg", "image/jpeg", data))
                        .with(user(owner)).with(csrf()))
                .andExpect(status().isCreated())
                .andReturn().getResponse().getContentAsString();
        return Long.parseLong(body.replaceAll(".*\"id\":(\\d+).*", "$1"));
    }

    @Test
    void uploadListGetDelete() throws Exception {
        long todoId = createTodo(alice);
        long first = upload(alice, todoId, JPEG);
        long second = upload(alice, todoId, PNG);

        mvc.perform(get("/api/todos").with(user(alice)))
                .andExpect(jsonPath("$[0].imageIds", contains((int) first, (int) second)));
        mvc.perform(get("/api/todos/{id}", todoId).with(user(alice)))
                .andExpect(jsonPath("$.imageIds", contains((int) first, (int) second)));

        // 中身から判定した種類で返す（送信時の申告は image/jpeg）
        mvc.perform(get("/api/todos/{id}/images/{imageId}", todoId, second).with(user(alice)))
                .andExpect(status().isOk())
                .andExpect(content().contentType("image/png"))
                .andExpect(content().bytes(PNG));

        mvc.perform(delete("/api/todos/{id}/images/{imageId}", todoId, first).with(user(alice)).with(csrf()))
                .andExpect(status().isNoContent());
        mvc.perform(get("/api/todos/{id}", todoId).with(user(alice)))
                .andExpect(jsonPath("$.imageIds", contains((int) second)));
        mvc.perform(delete("/api/todos/{id}/images/{imageId}", todoId, first).with(user(alice)).with(csrf()))
                .andExpect(status().isNotFound());
    }

    @Test
    void atMostThreeImages() throws Exception {
        long todoId = createTodo(alice);
        for (int i = 0; i < TodoImageService.MAX_IMAGES; i++) {
            upload(alice, todoId, JPEG);
        }
        mvc.perform(multipart("/api/todos/{id}/images", todoId)
                        .file(new MockMultipartFile("file", "photo.jpg", "image/jpeg", JPEG))
                        .with(user(alice)).with(csrf()))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.errors[0]").value("画像は 1 つの TODO に 3 枚まで添付できます"));
    }

    @Test
    void rejectsNonImage() throws Exception {
        long todoId = createTodo(alice);
        mvc.perform(multipart("/api/todos/{id}/images", todoId)
                        .file(new MockMultipartFile("file", "x.jpg", "image/jpeg", "<html>".getBytes()))
                        .with(user(alice)).with(csrf()))
                .andExpect(status().isBadRequest());
    }

    @Test
    void otherUsersImagesAreNotFound() throws Exception {
        long todoId = createTodo(alice);
        long imageId = upload(alice, todoId, JPEG);

        mvc.perform(get("/api/todos/{id}/images/{imageId}", todoId, imageId).with(user(bob)))
                .andExpect(status().isNotFound());
        mvc.perform(delete("/api/todos/{id}/images/{imageId}", todoId, imageId).with(user(bob)).with(csrf()))
                .andExpect(status().isNotFound());
        mvc.perform(multipart("/api/todos/{id}/images", todoId)
                        .file(new MockMultipartFile("file", "photo.jpg", "image/jpeg", JPEG))
                        .with(user(bob)).with(csrf()))
                .andExpect(status().isNotFound());
    }

    @Test
    void deletingTodoDeletesImages() throws Exception {
        long todoId = createTodo(alice);
        long imageId = upload(alice, todoId, JPEG);
        mvc.perform(delete("/api/todos/{id}", todoId).with(user(alice)).with(csrf()))
                .andExpect(status().isNoContent());
        assertThat(images.findById(imageId)).isEmpty();
    }

    @Test
    void detectsImageTypes() {
        assertThat(TodoImageService.detectImageType(JPEG)).isEqualTo("image/jpeg");
        assertThat(TodoImageService.detectImageType(PNG)).isEqualTo("image/png");
        assertThat(TodoImageService.detectImageType(
                new byte[] {0, 0, 0, 0x18, 'f', 't', 'y', 'p', 'h', 'e', 'i', 'c'})).isEqualTo("image/heic");
        assertThat(TodoImageService.detectImageType("GIF89a".getBytes())).isEqualTo("image/gif");
        assertThat(TodoImageService.detectImageType("<svg>".getBytes())).isNull();
        assertThat(TodoImageService.detectImageType(new byte[0])).isNull();
    }
}
