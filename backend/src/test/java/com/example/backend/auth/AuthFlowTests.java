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

/** 新規登録・サインイン・パスワード変更 */
class AuthFlowTests extends AuthTestSupport {

    @Test
    void signUpWithCodeAndUseTodos() throws Exception {
        String email = newEmail();
        String code = registerAndGetCode(email);
        assertThat(mailTo(email).getSubject()).contains(code);

        // 2 回のパスワードが違う → 400
        sendActivate(email, code, "password1", "password2")
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.errors", hasItem("パスワードと確認用パスワードが一致しません")));

        // 正しく設定 → サインイン済みになり TODO を使える（大文字・前後空白のメールアドレスでもよい）
        MockHttpSession session = activate(" " + email.toUpperCase() + " ", code, "password1");
        mvc.perform(get("/api/auth/me").session(session))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.email").value(email));
        send(post("/api/todos"), session, "{\"title\":\"最初の TODO\"}")
                .andExpect(status().isCreated());

        // 同じコードは 2 回使えない
        sendActivate(email, code, "password2", "password2").andExpect(status().isBadRequest());
    }

    @Test
    void codeMustBeSixDigits() throws Exception {
        String email = newEmail();
        registerAndGetCode(email);
        sendActivate(email, "12345a", "password1", "password1")
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.errors", hasItem("確認コードは6桁の数字で入力してください")));
    }

    @Test
    void wrongCodeOrUnknownEmailGivesSameError() throws Exception {
        String email = newEmail();
        String code = registerAndGetCode(email);
        String wrong = code.equals("000000") ? "111111" : "000000";

        String wrongCodeError = sendActivate(email, wrong, "password1", "password1")
                .andExpect(status().isBadRequest())
                .andReturn().getResponse().getContentAsString();
        String unknownEmailError = sendActivate(newEmail(), code, "password1", "password1")
                .andExpect(status().isBadRequest())
                .andReturn().getResponse().getContentAsString();
        assertThat(unknownEmailError).isEqualTo(wrongCodeError);

        // 1 回間違えても、正しいコードなら登録できる
        activate(email, code, "password1");
    }

    @Test
    void codeIsInvalidatedAfterTooManyFailures() throws Exception {
        String email = newEmail();
        String code = registerAndGetCode(email);
        String wrong = code.equals("000000") ? "111111" : "000000";
        for (int i = 0; i < AccountService.MAX_CODE_ATTEMPTS; i++) {
            sendActivate(email, wrong, "password1", "password1").andExpect(status().isBadRequest());
        }
        // 上限に達したので、正しいコードでも登録できない
        sendActivate(email, code, "password1", "password1").andExpect(status().isBadRequest());

        // 確認コードを再送すれば登録できる
        activate(email, registerAndGetCode(email), "password1");
    }

    @Test
    void weakPasswordIsRejected() throws Exception {
        String email = newEmail();
        String code = registerAndGetCode(email);
        sendActivate(email, code, "short", "short")
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.errors", hasItem(AuthDtos.PASSWORD_MESSAGE)));
    }

    @Test
    void resendingInvalidatesOldCode() throws Exception {
        String email = newEmail();
        String oldCode = registerAndGetCode(email);
        String newCode = registerAndGetCode(email);
        if (!oldCode.equals(newCode)) {
            sendActivate(email, oldCode, "password1", "password1").andExpect(status().isBadRequest());
        }
        activate(email, newCode, "password1");
    }

    @Test
    void registeringActiveEmailSendsNoticeInstead() throws Exception {
        String email = newEmail();
        createUser(email, "password1");

        clearMails();
        send(post("/api/auth/register"), "{\"email\":\"" + email + "\"}").andExpect(status().isAccepted());
        assertThat(mailTo(email).getText()).contains("すでに登録されています").doesNotContain("確認コード");
    }

    @Test
    void signInSignOutAndChangePassword() throws Exception {
        String email = newEmail();
        createUser(email, "password1");

        // 間違ったパスワード → 401
        login(email, "wrong-pass1")
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.errors", hasItem("メールアドレスまたはパスワードが正しくありません")));

        // 大文字・前後空白のメールアドレスでもサインインできる
        MockHttpSession session = loginOk(" " + email.toUpperCase() + " ", "password1");

        // 現在のパスワード違い → 400
        send(put("/api/account/password"), session,
                "{\"currentPassword\":\"wrong-pass1\",\"newPassword\":\"newpass123\",\"newPasswordConfirm\":\"newpass123\"}")
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.errors", hasItem("現在のパスワードが正しくありません")));

        // 変更成功 → お知らせメール。このセッションはサインインしたまま
        clearMails();
        send(put("/api/account/password"), session,
                "{\"currentPassword\":\"password1\",\"newPassword\":\"newpass123\",\"newPasswordConfirm\":\"newpass123\"}")
                .andExpect(status().isNoContent());
        assertThat(mailTo(email).getSubject()).contains("パスワードを変更しました");
        mvc.perform(get("/api/todos").session(session)).andExpect(status().isOk());

        // サインアウト → 未サインイン
        send(post("/api/auth/logout"), session, "").andExpect(status().isNoContent());
        mvc.perform(get("/api/auth/me").session(session)).andExpect(status().isNoContent());

        // 新しいパスワードでサインインできる
        loginOk(email, "newpass123");
    }

    @Test
    void changingPasswordSignsOutOtherSessions() throws Exception {
        String email = newEmail();
        MockHttpSession browserA = createUser(email, "password1");
        MockHttpSession browserB = loginOk(email, "password1");

        send(put("/api/account/password"), browserA,
                "{\"currentPassword\":\"password1\",\"newPassword\":\"newpass123\",\"newPasswordConfirm\":\"newpass123\"}")
                .andExpect(status().isNoContent());

        mvc.perform(get("/api/todos").session(browserA)).andExpect(status().isOk());
        mvc.perform(get("/api/todos").session(browserB)).andExpect(status().isUnauthorized());
    }

    @Test
    void unactivatedUserCannotSignIn() throws Exception {
        String email = newEmail();
        registerAndGetCode(email);
        login(email, "password1").andExpect(status().isUnauthorized());
    }
}
