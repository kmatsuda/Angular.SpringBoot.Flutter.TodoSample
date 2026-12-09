package com.example.backend.cleanup;

import com.example.backend.security.RequestThrottle;
import com.example.backend.user.AppUserRepository;
import com.example.backend.user.UserTokenRepository;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDateTime;

/**
 * 定期削除（既定は 1 時間ごと。app.cleanup.cron で変更）
 *
 * 1. 期限切れ・使用済みのトークン（user_tokens）
 * 2. 登録 URL の期限が切れたままの未アクティベーションユーザー（users）
 * 3. 試行回数制限のメモリ上の古い記録
 */
@Component
public class CleanupJob {

    private static final Logger log = LoggerFactory.getLogger(CleanupJob.class);

    private final UserTokenRepository tokens;
    private final AppUserRepository users;
    private final RequestThrottle throttle;

    public CleanupJob(UserTokenRepository tokens, AppUserRepository users, RequestThrottle throttle) {
        this.tokens = tokens;
        this.users = users;
        this.throttle = throttle;
    }

    @Scheduled(cron = "${app.cleanup.cron}")
    @Transactional
    public void run() {
        int deletedTokens = tokens.deleteExpiredOrUsed(LocalDateTime.now());
        int deletedUsers = users.deleteUnactivatedWithoutTokens();
        int purgedKeys = throttle.purge();
        if (deletedTokens + deletedUsers + purgedKeys > 0) {
            log.info("定期削除: トークン {} 件、未アクティベーションユーザー {} 件、試行回数の記録 {} 件",
                    deletedTokens, deletedUsers, purgedKeys);
        }
    }
}
