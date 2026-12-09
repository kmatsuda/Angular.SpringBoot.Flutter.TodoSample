package com.example.backend.auth;

import org.mockito.ArgumentCaptor;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.MediaType;
import org.springframework.mail.SimpleMailMessage;
import org.springframework.mail.javamail.JavaMailSender;
import org.springframework.mock.web.MockHttpSession;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;

import java.util.List;
import java.util.UUID;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.atLeastOnce;
import static org.mockito.Mockito.clearInvocations;
import static org.mockito.Mockito.verify;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.csrf;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** 認証まわりのテストの共通処理（メール送信はモックで受ける） */
@SpringBootTest
@AutoConfigureMockMvc
abstract class AuthTestSupport {

    @Autowired
    protected MockMvc mvc;

    @MockitoBean
    protected JavaMailSender mailSender;

    protected static String newEmail() {
        return "user-" + UUID.randomUUID() + "@example.com";
    }

    /** JSON を送る（CSRF トークン付き） */
    protected ResultActions send(MockHttpServletRequestBuilder builder, String json) throws Exception {
        return mvc.perform(builder.with(csrf()).contentType(MediaType.APPLICATION_JSON).content(json));
    }

    protected ResultActions send(MockHttpServletRequestBuilder builder, MockHttpSession session, String json) throws Exception {
        return send(builder.session(session), json);
    }

    /** 直前に clearMails() してから送られたメール */
    protected List<SimpleMailMessage> sentMails() {
        ArgumentCaptor<SimpleMailMessage> captor = ArgumentCaptor.forClass(SimpleMailMessage.class);
        verify(mailSender, atLeastOnce()).send(captor.capture());
        return captor.getAllValues();
    }

    protected SimpleMailMessage mailTo(String to) {
        return sentMails().stream()
                .filter(m -> m.getTo() != null && List.of(m.getTo()).contains(to))
                .reduce((first, second) -> second)
                .orElseThrow(() -> new AssertionError(to + " 宛てのメールがありません"));
    }

    protected void clearMails() {
        clearInvocations(mailSender);
    }

    /** メール本文から「path?token=...」のトークンを取り出す */
    protected static String tokenIn(SimpleMailMessage mail, String path) {
        Matcher m = Pattern.compile(Pattern.quote(path) + "\\?token=([A-Za-z0-9_-]+)").matcher(mail.getText());
        assertThat(m.find()).as("メール本文に %s の URL がある", path).isTrue();
        return m.group(1);
    }

    /** メール本文から 6 桁の確認コードを取り出す */
    protected static String codeIn(SimpleMailMessage mail) {
        Matcher m = Pattern.compile("確認コード: (\\d{6})").matcher(mail.getText());
        assertThat(m.find()).as("メール本文に確認コードがある").isTrue();
        return m.group(1);
    }

    /** 新規登録して、メールで届いた確認コードを返す */
    protected String registerAndGetCode(String email) throws Exception {
        clearMails();
        send(post("/api/auth/register"), "{\"email\":\"" + email + "\"}").andExpect(status().isAccepted());
        return codeIn(mailTo(email.toLowerCase()));
    }

    protected ResultActions sendActivate(String email, String code, String password, String passwordConfirm)
            throws Exception {
        return send(post("/api/auth/activate"), "{\"email\":\"" + email + "\",\"code\":\"" + code
                + "\",\"password\":\"" + password + "\",\"passwordConfirm\":\"" + passwordConfirm + "\"}");
    }

    protected MockHttpSession activate(String email, String code, String password) throws Exception {
        return (MockHttpSession) sendActivate(email, code, password, password)
                .andExpect(status().isOk())
                .andReturn().getRequest().getSession(false);
    }

    /** 有効なユーザーを作ってサインイン済みのセッションを返す */
    protected MockHttpSession createUser(String email, String password) throws Exception {
        return activate(email, registerAndGetCode(email), password);
    }

    protected ResultActions login(String email, String password) throws Exception {
        return send(post("/api/auth/login"), "{\"email\":\"" + email + "\",\"password\":\"" + password + "\"}");
    }

    protected MockHttpSession loginOk(String email, String password) throws Exception {
        return (MockHttpSession) login(email, password)
                .andExpect(status().isOk())
                .andReturn().getRequest().getSession(false);
    }
}
