package com.example.backend.user;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.PrePersist;
import jakarta.persistence.PreUpdate;
import jakarta.persistence.Table;

import java.time.LocalDateTime;

/**
 * ユーザー（users テーブル）
 *
 * 新規登録直後はパスワード未設定・無効（enabled=false）で、
 * メールで届いた確認コードとパスワードを入力すると有効になる。
 */
@Entity
@Table(name = "users")
public class AppUser {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    /** 小文字に正規化したメールアドレス（サインイン ID） */
    @Column(nullable = false, unique = true, length = 254)
    private String email;

    /** パスワードのハッシュ（{bcrypt}...）。アクティベーション前は null */
    @Column(length = 100)
    private String passwordHash;

    @Column(nullable = false)
    private boolean enabled;

    /**
     * セッションの世代。パスワードを変更・再設定すると 1 増え、
     * それより前にサインインした他のブラウザのセッションは無効になる（SessionValidationFilter）。
     *
     * 注意: 型を "int" と明示している。"integer" 型の列が id より前に並ぶと、Hibernate の SQLite 方言が
     * id 列の型を出力せず、SQLite の自動採番（INTEGER PRIMARY KEY）が効かなくなるため。
     */
    @Column(nullable = false, columnDefinition = "int")
    private int sessionVersion;

    @Column(nullable = false, updatable = false)
    private LocalDateTime createdAt;

    @Column(nullable = false)
    private LocalDateTime updatedAt;

    protected AppUser() {
    }

    public AppUser(String email) {
        this.email = email;
    }

    @PrePersist
    void onCreate() {
        createdAt = LocalDateTime.now();
        updatedAt = createdAt;
    }

    @PreUpdate
    void onUpdate() {
        updatedAt = LocalDateTime.now();
    }

    /** パスワードを設定してアカウントを有効にする */
    public void activate(String passwordHash) {
        this.passwordHash = passwordHash;
        this.enabled = true;
    }

    /** パスワード変更・再設定。他のセッションを無効にするため世代を進める */
    public void changePassword(String passwordHash) {
        this.passwordHash = passwordHash;
        this.sessionVersion++;
    }

    public void changeEmail(String email) {
        this.email = email;
    }

    public Long getId() { return id; }
    public String getEmail() { return email; }
    public String getPasswordHash() { return passwordHash; }
    public boolean isEnabled() { return enabled; }
    public int getSessionVersion() { return sessionVersion; }
    public LocalDateTime getCreatedAt() { return createdAt; }
    public LocalDateTime getUpdatedAt() { return updatedAt; }
}
