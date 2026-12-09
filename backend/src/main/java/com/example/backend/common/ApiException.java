package com.example.backend.common;

import org.springframework.http.HttpStatus;

/** 画面に表示するメッセージ付きでエラー応答を返すための例外 */
public class ApiException extends RuntimeException {

    private final HttpStatus status;

    public ApiException(HttpStatus status, String message) {
        super(message);
        this.status = status;
    }

    public HttpStatus getStatus() {
        return status;
    }
}
