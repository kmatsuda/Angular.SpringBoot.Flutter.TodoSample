package com.example.backend.user;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.FetchType;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.Table;

import java.time.LocalDateTime;

/**
 * メールで送るトークン（user_tokens テーブル）
 *
 * 新規登録（6 桁の確認コード）・パスワード再設定・メールアドレス変更（URL のトークン）で共通に使う。
 * トークンそのものは保存せず、SHA-256 ハッシュだけを保存する
 * （DB が漏れても URL を復元できないようにするため）。
 */
@Entity
@Table(name = "user_tokens")
public class UserToken {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "user_id", nullable = false)
    private AppUser user;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 20)
    private TokenPurpose purpose;

    @Column(nullable = false, unique = true, length = 64)
    private String tokenHash;

    /** メールアドレス変更のときだけ: 変更後のアドレス */
    @Column(length = 254)
    private String newEmail;

    @Column(nullable = false)
    private LocalDateTime expiresAt;

    /** 使用済みになった日時（未使用なら null） */
    private LocalDateTime usedAt;

    /** 確認コードの入力を間違えた回数（新規登録のときだけ使う） */
    @Column(nullable = false, columnDefinition = "int default 0 not null")
    private int failedAttempts;

    protected UserToken() {
    }

    public UserToken(AppUser user, TokenPurpose purpose, String tokenHash, String newEmail, LocalDateTime expiresAt) {
        this.user = user;
        this.purpose = purpose;
        this.tokenHash = tokenHash;
        this.newEmail = newEmail;
        this.expiresAt = expiresAt;
    }

    public boolean isUsable(LocalDateTime now) {
        return usedAt == null && now.isBefore(expiresAt);
    }

    public void markUsed(LocalDateTime now) {
        this.usedAt = now;
    }

    /** 確認コードの入力ミスを記録し、これまでの回数を返す */
    public int recordFailedAttempt() {
        return ++failedAttempts;
    }

    public Long getId() { return id; }
    public AppUser getUser() { return user; }
    public TokenPurpose getPurpose() { return purpose; }
    public String getTokenHash() { return tokenHash; }
    public String getNewEmail() { return newEmail; }
    public LocalDateTime getExpiresAt() { return expiresAt; }
    public LocalDateTime getUsedAt() { return usedAt; }
    public int getFailedAttempts() { return failedAttempts; }
}
