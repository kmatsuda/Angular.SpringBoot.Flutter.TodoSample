package com.example.backend.config;

import com.example.backend.common.ApiException;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.mail.MailException;
import org.springframework.security.core.AuthenticationException;
import org.springframework.web.bind.MethodArgumentNotValidException;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import org.springframework.web.multipart.MaxUploadSizeExceededException;
import org.springframework.web.multipart.support.MissingServletRequestPartException;

import java.util.List;
import java.util.Map;

/** エラーを {"errors": [...]} 形式で返す（フロントエンドはこの形を前提にしている） */
@RestControllerAdvice
public class GlobalExceptionHandler {

    private static final Logger log = LoggerFactory.getLogger(GlobalExceptionHandler.class);

    @ExceptionHandler(MethodArgumentNotValidException.class)
    @ResponseStatus(HttpStatus.BAD_REQUEST)
    public Map<String, List<String>> handleValidation(MethodArgumentNotValidException ex) {
        List<String> errors = ex.getBindingResult().getFieldErrors().stream()
                .map(e -> e.getDefaultMessage())
                .distinct()
                .toList();
        return Map.of("errors", errors);
    }

    @ExceptionHandler(ApiException.class)
    public ResponseEntity<Map<String, List<String>>> handleApi(ApiException ex) {
        return ResponseEntity.status(ex.getStatus()).body(Map.of("errors", List.of(ex.getMessage())));
    }

    /** サインイン失敗（未登録・パスワード違い・未アクティベーションを区別せず同じメッセージにする） */
    @ExceptionHandler(AuthenticationException.class)
    @ResponseStatus(HttpStatus.UNAUTHORIZED)
    public Map<String, List<String>> handleAuthentication(AuthenticationException ex) {
        return Map.of("errors", List.of("メールアドレスまたはパスワードが正しくありません"));
    }

    /** 画像が大きすぎる（spring.servlet.multipart.max-file-size） */
    @ExceptionHandler(MaxUploadSizeExceededException.class)
    @ResponseStatus(HttpStatus.CONTENT_TOO_LARGE)
    public Map<String, List<String>> handleTooLarge(MaxUploadSizeExceededException ex) {
        return Map.of("errors", List.of("画像のサイズは 5MB までです"));
    }

    @ExceptionHandler(MissingServletRequestPartException.class)
    @ResponseStatus(HttpStatus.BAD_REQUEST)
    public Map<String, List<String>> handleMissingPart(MissingServletRequestPartException ex) {
        return Map.of("errors", List.of("画像が送信されていません"));
    }

    @ExceptionHandler(MailException.class)
    @ResponseStatus(HttpStatus.SERVICE_UNAVAILABLE)
    public Map<String, List<String>> handleMail(MailException ex) {
        log.error("メール送信に失敗しました", ex);
        return Map.of("errors", List.of("メールを送信できませんでした。しばらくしてから再度お試しください"));
    }
}
