package com.example.backend.auth;

import org.junit.jupiter.api.Test;

import static org.hamcrest.Matchers.hasItem;
import static org.hamcrest.Matchers.startsWith;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** 試行回数の制限（テスト設定: サインイン失敗 5 回 / 15 分、メール 3 通 / 1 時間） */
class RateLimitTests extends AuthTestSupport {

    @Test
    void loginIsLockedAfterRepeatedFailures() throws Exception {
        String email = newEmail();
        createUser(email, "password1");

        for (int i = 0; i < 5; i++) {
            login(email, "wrong-pass1").andExpect(status().isUnauthorized());
        }
        // 正しいパスワードでもロック中は入れない
        login(email, "password1")
                .andExpect(status().isTooManyRequests())
                .andExpect(jsonPath("$.errors[0]", startsWith("サインインの失敗が続いたため")));
    }

    @Test
    void successResetsFailureCount() throws Exception {
        String email = newEmail();
        createUser(email, "password1");

        for (int i = 0; i < 4; i++) {
            login(email, "wrong-pass1").andExpect(status().isUnauthorized());
        }
        loginOk(email, "password1");
        for (int i = 0; i < 4; i++) {
            login(email, "wrong-pass1").andExpect(status().isUnauthorized());
        }
        loginOk(email, "password1");
    }

    @Test
    void mailsToSameAddressAreLimited() throws Exception {
        String email = newEmail();
        for (int i = 0; i < 3; i++) {
            send(post("/api/auth/register"), "{\"email\":\"" + email + "\"}").andExpect(status().isAccepted());
        }
        send(post("/api/auth/register"), "{\"email\":\"" + email + "\"}")
                .andExpect(status().isTooManyRequests());
        // パスワード再設定メールも同じ枠で数える
        send(post("/api/auth/password-reset/request"), "{\"email\":\"" + email + "\"}")
                .andExpect(status().isTooManyRequests())
                .andExpect(jsonPath("$.errors", hasItem("短時間に何度もメール送信が依頼されました。しばらくしてから再度お試しください")));
    }
}
