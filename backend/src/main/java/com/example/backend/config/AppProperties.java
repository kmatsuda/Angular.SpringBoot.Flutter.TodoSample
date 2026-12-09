package com.example.backend.config;

import org.springframework.boot.context.properties.ConfigurationProperties;

import java.time.Duration;

/**
 * アプリ独自の設定（application.properties の app.*）
 *
 * @param frontendBaseUrl      メール本文に書く URL の基点（Angular の URL）
 * @param mailFrom             送信元メールアドレス
 * @param activationExpiry     新規登録の確認コードの有効期間
 * @param passwordResetExpiry  パスワード再設定 URL の有効期間
 * @param emailChangeExpiry    メールアドレス変更の確認 URL の有効期間
 * @param rateLimit            試行回数の制限
 */
@ConfigurationProperties(prefix = "app")
public record AppProperties(
        String frontendBaseUrl,
        String mailFrom,
        Duration activationExpiry,
        Duration passwordResetExpiry,
        Duration emailChangeExpiry,
        RateLimit rateLimit) {

    /**
     * @param loginMaxFailures       同じメールアドレスでのサインイン失敗の上限（loginLockDuration の間）
     * @param loginMaxFailuresPerIp  同じ IP アドレスからのサインイン失敗の上限
     * @param loginLockDuration      失敗を数える期間（上限に達するとこの期間ロック）
     * @param mailMaxPerEmail        同じメールアドレス宛ての確認メール送信の上限（mailWindow の間）
     * @param mailMaxPerIp           同じ IP アドレスからの確認メール送信依頼の上限
     * @param mailWindow             メール送信回数を数える期間
     */
    public record RateLimit(
            int loginMaxFailures,
            int loginMaxFailuresPerIp,
            Duration loginLockDuration,
            int mailMaxPerEmail,
            int mailMaxPerIp,
            Duration mailWindow) {
    }
}
