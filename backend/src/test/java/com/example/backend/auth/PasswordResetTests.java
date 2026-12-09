package com.example.backend.auth;

import org.junit.jupiter.api.Test;
import org.springframework.mail.SimpleMailMessage;
import org.springframework.mock.web.MockHttpSession;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** パスワードを忘れたときの再設定 */
class PasswordResetTests extends AuthTestSupport {

    private String requestReset(String email) throws Exception {
        clearMails();
        send(post("/api/auth/password-reset/request"), "{\"email\":\"" + email + "\"}")
                .andExpect(status().isAccepted());
        return tokenIn(mailTo(email), "/reset-password");
    }

    @Test
    void resetPasswordAndSignIn() throws Exception {
        String email = newEmail();
        MockHttpSession oldSession = createUser(email, "password1");
        String token = requestReset(email);

        mvc.perform(get("/api/auth/password-reset/{token}", token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.email").value(email));

        // 新しいパスワードを設定 → そのままサインイン
        MockHttpSession session = (MockHttpSession) send(post("/api/auth/password-reset"),
                "{\"token\":\"" + token + "\",\"password\":\"reset1234\",\"passwordConfirm\":\"reset1234\"}")
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.email").value(email))
                .andReturn().getRequest().getSession(false);
        mvc.perform(get("/api/todos").session(session)).andExpect(status().isOk());

        // 以前のセッションは無効、旧パスワードは使えない、新パスワードで入れる
        mvc.perform(get("/api/todos").session(oldSession)).andExpect(status().isUnauthorized());
        login(email, "password1").andExpect(status().isUnauthorized());
        loginOk(email, "reset1234");

        // 同じ URL は 2 回使えない
        mvc.perform(get("/api/auth/password-reset/{token}", token)).andExpect(status().isBadRequest());
    }

    @Test
    void unknownEmailGetsSameResponseButNoMail() throws Exception {
        clearMails();
        send(post("/api/auth/password-reset/request"), "{\"email\":\"" + newEmail() + "\"}")
                .andExpect(status().isAccepted());
        verify(mailSender, never()).send(any(SimpleMailMessage.class));
    }

    @Test
    void unactivatedUserGetsNoResetMail() throws Exception {
        String email = newEmail();
        registerAndGetCode(email);
        clearMails();
        send(post("/api/auth/password-reset/request"), "{\"email\":\"" + email + "\"}")
                .andExpect(status().isAccepted());
        verify(mailSender, never()).send(any(SimpleMailMessage.class));
    }

    @Test
    void activationCodeCannotBeUsedForReset() throws Exception {
        String code = registerAndGetCode(newEmail());
        mvc.perform(get("/api/auth/password-reset/{token}", code)).andExpect(status().isBadRequest());
    }

    @Test
    void newerResetMailInvalidatesOlderOne() throws Exception {
        String email = newEmail();
        createUser(email, "password1");
        String first = requestReset(email);
        String second = requestReset(email);
        assertThat(first).isNotEqualTo(second);
        mvc.perform(get("/api/auth/password-reset/{token}", first)).andExpect(status().isBadRequest());
        mvc.perform(get("/api/auth/password-reset/{token}", second)).andExpect(status().isOk());
    }
}
