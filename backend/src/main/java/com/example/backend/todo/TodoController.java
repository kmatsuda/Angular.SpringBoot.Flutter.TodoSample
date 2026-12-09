package com.example.backend.todo;

import com.example.backend.auth.AuthUser;
import jakarta.validation.Valid;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

/**
 * TODO の CRUD REST API（サインイン必須。自分の TODO だけを操作できる）
 *
 * GET    /api/todos       一覧
 * GET    /api/todos/{id}  1件取得
 * POST   /api/todos       登録
 * PUT    /api/todos/{id}  更新
 * DELETE /api/todos/{id}  削除
 */
@RestController
@RequestMapping("/api/todos")
public class TodoController {

    private final TodoService service;

    public TodoController(TodoService service) {
        this.service = service;
    }

    @GetMapping
    public List<Todo> list(@AuthenticationPrincipal AuthUser user) {
        return service.findAll(user.getId());
    }

    @GetMapping("/{id}")
    public Todo get(@AuthenticationPrincipal AuthUser user, @PathVariable Long id) {
        return service.findById(user.getId(), id);
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public Todo create(@AuthenticationPrincipal AuthUser user, @Valid @RequestBody TodoRequest request) {
        return service.create(user.getId(), request);
    }

    @PutMapping("/{id}")
    public Todo update(@AuthenticationPrincipal AuthUser user, @PathVariable Long id,
                       @Valid @RequestBody TodoRequest request) {
        return service.update(user.getId(), id, request);
    }

    @DeleteMapping("/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void delete(@AuthenticationPrincipal AuthUser user, @PathVariable Long id) {
        service.delete(user.getId(), id);
    }
}
