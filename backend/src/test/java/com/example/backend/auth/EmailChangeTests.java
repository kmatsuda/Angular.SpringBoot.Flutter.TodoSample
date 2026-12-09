package com.example.backend.auth;

import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockHttpSession;

import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.hasItem;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** メールアドレス変更 */
class EmailChangeTests extends AuthTestSupport {

    private String requestChange(MockHttpSession session, String newEmail, String password) throws Exception {
        clearMails();
        send(put("/api/account/email"), session,
                "{\"newEmail\":\"" + newEmail + "\",\"currentPassword\":\"" + password + "\"}")
                .andExpect(status().isAccepted());
        return tokenIn(mailTo(newEmail), "/confirm-email");
    }

    @Test
    void changeEmail() throws Exception {
        String oldEmail = newEmail();
        String newEmail = newEmail();
        MockHttpSession session = createUser(oldEmail, "password1");
        send(post("/api/todos"), session, "{\"title\":\"引き継がれる TODO\"}").andExpect(status().isCreated());

        String token = requestChange(session, newEmail, "password1");
        // 変更前のアドレスにも通知が届く
        assertThat(mailTo(oldEmail).getText()).contains(newEmail);
        // 確認前はまだ古いアドレスのまま
        mvc.perform(get("/api/auth/me").session(session)).andExpect(jsonPath("$.email").value(oldEmail));

        mvc.perform(get("/api/account/email/confirm/{token}", token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.email").value(newEmail));

        // 確認 URL はサインインしていないブラウザで開いてもよい
        send(post("/api/account/email/confirm"), "{\"token\":\"" + token + "\"}")
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.email").value(newEmail));

        // サインイン中のセッションにも反映される
        mvc.perform(get("/api/auth/me").session(session)).andExpect(jsonPath("$.email").value(newEmail));

        // 新しいアドレスでサインインでき、TODO も引き継がれる。古いアドレスでは入れない
        MockHttpSession again = loginOk(newEmail, "password1");
        mvc.perform(get("/api/todos").session(again)).andExpect(jsonPath("$[0].title").value("引き継がれる TODO"));
        login(oldEmail, "password1").andExpect(status().isUnauthorized());

        // 同じ URL は 2 回使えない
        send(post("/api/account/email/confirm"), "{\"token\":\"" + token + "\"}").andExpect(status().isBadRequest());
    }

    @Test
    void wrongPasswordIsRejected() throws Exception {
        MockHttpSession session = createUser(newEmail(), "password1");
        send(put("/api/account/email"), session,
                "{\"newEmail\":\"" + newEmail() + "\",\"currentPassword\":\"wrong-pass1\"}")
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.errors", hasItem("現在のパスワードが正しくありません")));
    }

    @Test
    void emailUsedByAnotherUserIsRejected() throws Exception {
        String taken = newEmail();
        createUser(taken, "password1");
        MockHttpSession session = createUser(newEmail(), "password1");
        send(put("/api/account/email"), session,
                "{\"newEmail\":\"" + taken + "\",\"currentPassword\":\"password1\"}")
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.errors", hasItem("このメールアドレスはすでに使用されています")));
    }

    @Test
    void addressTakenBeforeConfirmationIsRejected() throws Exception {
        String target = newEmail();
        MockHttpSession session = createUser(newEmail(), "password1");
        String token = requestChange(session, target, "password1");

        // 確認前に別の人が同じアドレスで登録を完了した
        createUser(target, "password1");
        send(post("/api/account/email/confirm"), "{\"token\":\"" + token + "\"}")
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.errors", hasItem("このメールアドレスはすでに使用されています")));
    }

    @Test
    void pendingRegistrationWithSameAddressIsReplaced() throws Exception {
        String target = newEmail();
        registerAndGetCode(target); // 登録途中（未アクティベーション）
        MockHttpSession session = createUser(newEmail(), "password1");
        String token = requestChange(session, target, "password1");

        send(post("/api/account/email/confirm"), "{\"token\":\"" + token + "\"}")
                .andExpect(status().isOk());
        loginOk(target, "password1");
    }

    @Test
    void requiresSignIn() throws Exception {
        send(put("/api/account/email"), "{\"newEmail\":\"" + newEmail() + "\",\"currentPassword\":\"password1\"}")
                .andExpect(status().isUnauthorized());
    }
}
