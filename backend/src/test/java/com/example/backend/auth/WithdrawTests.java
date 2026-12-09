package com.example.backend.auth;

import com.example.backend.todo.TodoRepository;
import com.example.backend.user.AppUserRepository;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.mock.web.MockHttpSession;

import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.hasItem;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** 退会 */
class WithdrawTests extends AuthTestSupport {

    @Autowired
    AppUserRepository users;

    @Autowired
    TodoRepository todos;

    @Test
    void withdraw() throws Exception {
        String email = newEmail();
        MockHttpSession session = createUser(email, "password1");
        MockHttpSession otherBrowser = loginOk(email, "password1");
        send(post("/api/todos"), session, "{\"title\":\"消える TODO\"}").andExpect(status().isCreated());
        Long userId = users.findByEmail(email).orElseThrow().getId();

        // パスワード違い → 400
        send(post("/api/account/withdraw"), session, "{\"currentPassword\":\"wrong-pass1\"}")
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.errors", hasItem("現在のパスワードが正しくありません")));

        clearMails();
        send(post("/api/account/withdraw"), session, "{\"currentPassword\":\"password1\"}")
                .andExpect(status().isNoContent());

        // データが消え、お知らせメールが届き、どのブラウザでもサインアウト済み
        assertThat(users.findById(userId)).isEmpty();
        assertThat(todos.findAllByUserIdOrderByIdDesc(userId)).isEmpty();
        assertThat(mailTo(email).getSubject()).contains("退会");
        mvc.perform(get("/api/auth/me").session(session)).andExpect(status().isNoContent());
        mvc.perform(get("/api/todos").session(otherBrowser)).andExpect(status().isUnauthorized());
        login(email, "password1").andExpect(status().isUnauthorized());

        // 同じアドレスで登録し直せる
        createUser(email, "password2");
    }
}
