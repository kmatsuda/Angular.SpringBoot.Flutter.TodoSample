package com.example.backend.security;

import com.example.backend.common.ApiException;
import com.example.backend.config.AppProperties;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;

import java.time.Duration;

/**
 * 試行回数の制限（総当たり攻撃・メールの大量送信対策）
 *
 * - サインイン: 同じメールアドレス / 同じ IP の失敗が上限に達すると、しばらく受け付けない
 * - 確認メール（新規登録・パスワード再設定・メールアドレス変更）: 宛先ごと / IP ごとの送信回数を制限
 */
@Service
public class RequestThrottle {

    private final RateLimiter limiter;
    private final AppProperties.RateLimit limits;

    public RequestThrottle(RateLimiter limiter, AppProperties props) {
        this.limiter = limiter;
        this.limits = props.rateLimit();
    }

    /** サインインの前に呼ぶ。ロック中なら 429 */
    public void checkLogin(String email, String ip) {
        Duration window = limits.loginLockDuration();
        if (limiter.isLimited(loginEmailKey(email), limits.loginMaxFailures(), window)
                || limiter.isLimited(loginIpKey(ip), limits.loginMaxFailuresPerIp(), window)) {
            throw new ApiException(HttpStatus.TOO_MANY_REQUESTS,
                    "サインインの失敗が続いたため、一時的にロックしています。%d 分ほどしてから再度お試しください"
                            .formatted(window.toMinutes()));
        }
    }

    public void loginFailed(String email, String ip) {
        limiter.record(loginEmailKey(email));
        limiter.record(loginIpKey(ip));
    }

    /** サインインに成功したら、そのメールアドレスの失敗回数を消す */
    public void loginSucceeded(String email) {
        limiter.reset(loginEmailKey(email));
    }

    /** 確認メールを送る前に呼ぶ。上限を超えていれば 429 */
    public void acquireMailQuota(String email, String ip) {
        Duration window = limits.mailWindow();
        boolean ipOk = limiter.tryAcquire("mail:ip:" + ip, limits.mailMaxPerIp(), window);
        boolean emailOk = ipOk && limiter.tryAcquire("mail:email:" + email, limits.mailMaxPerEmail(), window);
        if (!emailOk) {
            throw new ApiException(HttpStatus.TOO_MANY_REQUESTS,
                    "短時間に何度もメール送信が依頼されました。しばらくしてから再度お試しください");
        }
    }

    /** 定期削除用: 一番長い期間より古い記録を捨てる */
    public int purge() {
        Duration longest = limits.loginLockDuration().compareTo(limits.mailWindow()) > 0
                ? limits.loginLockDuration() : limits.mailWindow();
        return limiter.purge(longest);
    }

    private static String loginEmailKey(String email) {
        return "login:email:" + email;
    }

    private static String loginIpKey(String ip) {
        return "login:ip:" + ip;
    }
}
