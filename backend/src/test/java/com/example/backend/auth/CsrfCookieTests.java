package com.example.backend.auth;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.mail.javamail.JavaMailSender;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/**
 * 未サインインでも XSRF-TOKEN Cookie が発行されること（Angular が POST 時に使う）。
 * 他のテストの csrf() は CSRF リポジトリをテスト用に差し替えるため、別コンテキストで実行する。
 */
@SpringBootTest(properties = "test.context=csrf-cookie")
@AutoConfigureMockMvc
class CsrfCookieTests {

    @Autowired
    MockMvc mvc;

    @MockitoBean
    JavaMailSender mailSender;

    @Test
    void csrfCookieIsIssued() throws Exception {
        var response = mvc.perform(get("/api/auth/me"))
                .andExpect(status().isNoContent())
                .andReturn().getResponse();
        assertThat(response.getCookie("XSRF-TOKEN")).isNotNull();
        assertThat(response.getCookie("XSRF-TOKEN").isHttpOnly()).isFalse();
    }
}
