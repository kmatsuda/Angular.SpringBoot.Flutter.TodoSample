package com.example.backend.cleanup;

import com.example.backend.user.AppUser;
import com.example.backend.user.AppUserRepository;
import com.example.backend.user.TokenPurpose;
import com.example.backend.user.UserToken;
import com.example.backend.user.UserTokenRepository;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.mail.javamail.JavaMailSender;
import org.springframework.test.context.bean.override.mockito.MockitoBean;

import java.time.LocalDateTime;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;

@SpringBootTest
class CleanupJobTests {

    @Autowired
    CleanupJob job;

    @Autowired
    AppUserRepository users;

    @Autowired
    UserTokenRepository tokens;

    @MockitoBean
    JavaMailSender mailSender;

    private AppUser user(boolean enabled) {
        AppUser user = new AppUser("cleanup-" + UUID.randomUUID() + "@example.com");
        if (enabled) {
            user.activate("{noop}password1");
        }
        return users.save(user);
    }

    private UserToken token(AppUser user, TokenPurpose purpose, LocalDateTime expiresAt, boolean used) {
        UserToken token = new UserToken(user, purpose, UUID.randomUUID().toString().replace("-", ""), null, expiresAt);
        if (used) {
            token.markUsed(LocalDateTime.now());
        }
        return tokens.save(token);
    }

    @Test
    void deletesExpiredTokensAndAbandonedRegistrations() {
        LocalDateTime past = LocalDateTime.now().minusHours(1);
        LocalDateTime future = LocalDateTime.now().plusHours(1);

        AppUser abandoned = user(false);                       // 登録 URL の期限切れ → ユーザーごと削除
        UserToken expired = token(abandoned, TokenPurpose.ACTIVATION, past, false);
        AppUser pending = user(false);                         // まだ期限内 → 残す
        UserToken valid = token(pending, TokenPurpose.ACTIVATION, future, false);
        AppUser active = user(true);                           // 有効ユーザー → 残す（トークンだけ消える）
        UserToken used = token(active, TokenPurpose.PASSWORD_RESET, future, true);
        UserToken expiredReset = token(active, TokenPurpose.PASSWORD_RESET, past, false);

        job.run();

        assertThat(tokens.findById(expired.getId())).isEmpty();
        assertThat(tokens.findById(used.getId())).isEmpty();
        assertThat(tokens.findById(expiredReset.getId())).isEmpty();
        assertThat(tokens.findById(valid.getId())).isPresent();

        assertThat(users.findById(abandoned.getId())).isEmpty();
        assertThat(users.findById(pending.getId())).isPresent();
        assertThat(users.findById(active.getId())).isPresent();
    }
}
