package com.example.backend.todo;

import com.example.backend.auth.AuthUser;
import org.springframework.http.CacheControl;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;

import java.time.Duration;
import java.util.Map;

/**
 * TODO の画像の REST API（サインイン必須。自分の TODO の画像だけを操作できる）
 *
 * POST   /api/todos/{todoId}/images            追加（multipart/form-data の file）→ {"id": 画像の id}
 * GET    /api/todos/{todoId}/images/{imageId}  画像そのもの
 * DELETE /api/todos/{todoId}/images/{imageId}  削除
 *
 * TODO に付いている画像の id は、TODO の JSON の imageIds に入る。
 */
@RestController
@RequestMapping("/api/todos/{todoId}/images")
public class TodoImageController {

    private final TodoImageService service;

    public TodoImageController(TodoImageService service) {
        this.service = service;
    }

    @PostMapping(consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    @ResponseStatus(HttpStatus.CREATED)
    public Map<String, Long> add(@AuthenticationPrincipal AuthUser user, @PathVariable Long todoId,
                                 @RequestParam("file") MultipartFile file) {
        return Map.of("id", service.add(user.getId(), todoId, file).getId());
    }

    @GetMapping("/{imageId}")
    public ResponseEntity<byte[]> get(@AuthenticationPrincipal AuthUser user, @PathVariable Long todoId,
                                      @PathVariable Long imageId) {
        TodoImage image = service.get(user.getId(), todoId, imageId);
        // 画像は id ごとに変わらないので、端末にキャッシュしてよい（本人だけ）
        return ResponseEntity.ok()
                .contentType(MediaType.parseMediaType(image.getContentType()))
                .cacheControl(CacheControl.maxAge(Duration.ofDays(1)).cachePrivate())
                .body(image.getData());
    }

    @DeleteMapping("/{imageId}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void delete(@AuthenticationPrincipal AuthUser user, @PathVariable Long todoId, @PathVariable Long imageId) {
        service.delete(user.getId(), todoId, imageId);
    }
}
