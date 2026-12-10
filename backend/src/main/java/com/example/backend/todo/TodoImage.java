package com.example.backend.todo;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Index;
import jakarta.persistence.PrePersist;
import jakarta.persistence.Table;

import java.time.LocalDateTime;

/**
 * TODO に添付した画像（1 つの TODO に {@link TodoImageService#MAX_IMAGES} 枚まで）。
 * 画像そのものも SQLite に BLOB で保存する（TODO・ユーザーと一緒に消せるように）。
 */
@Entity
@Table(name = "todo_images", indexes = {
        @Index(name = "idx_todo_images_todo", columnList = "todo_id"),
        @Index(name = "idx_todo_images_user", columnList = "user_id")})
public class TodoImage {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(name = "todo_id", nullable = false)
    private Long todoId;

    /** 所有ユーザー（他のユーザーの画像を見せない・退会時にまとめて消すため） */
    @Column(name = "user_id", nullable = false)
    private Long userId;

    /** 中身から判定した種類（image/jpeg など）。送信側の申告は使わない */
    @Column(nullable = false, length = 50)
    private String contentType;

    /** SQLite の JDBC ドライバーは java.sql.Blob に対応しないため @Lob にせず byte[] のまま読み書きする */
    @Column(nullable = false, columnDefinition = "BLOB")
    private byte[] data;

    @Column(nullable = false, updatable = false)
    private LocalDateTime createdAt;

    protected TodoImage() {
    }

    public TodoImage(Long todoId, Long userId, String contentType, byte[] data) {
        this.todoId = todoId;
        this.userId = userId;
        this.contentType = contentType;
        this.data = data;
    }

    @PrePersist
    void onCreate() {
        createdAt = LocalDateTime.now();
    }

    public Long getId() { return id; }
    public Long getTodoId() { return todoId; }
    public Long getUserId() { return userId; }
    public String getContentType() { return contentType; }
    public byte[] getData() { return data; }
    public LocalDateTime getCreatedAt() { return createdAt; }
}
