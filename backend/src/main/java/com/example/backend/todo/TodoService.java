package com.example.backend.todo;

import com.example.backend.user.AppUserRepository;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;

/** TODO の CRUD。すべての操作はサインイン中ユーザーの TODO に限定する */
@Service
@Transactional
public class TodoService {

    private final TodoRepository repository;
    private final AppUserRepository users;

    public TodoService(TodoRepository repository, AppUserRepository users) {
        this.repository = repository;
        this.users = users;
    }

    @Transactional(readOnly = true)
    public List<Todo> findAll(Long userId) {
        return repository.findAllByUserIdOrderByIdDesc(userId);
    }

    @Transactional(readOnly = true)
    public Todo findById(Long userId, Long id) {
        return repository.findByIdAndUserId(id, userId).orElseThrow(() -> new TodoNotFoundException(id));
    }

    public Todo create(Long userId, TodoRequest request) {
        Todo todo = new Todo();
        todo.setUser(users.getReferenceById(userId));
        apply(todo, request);
        return repository.save(todo);
    }

    public Todo update(Long userId, Long id, TodoRequest request) {
        Todo todo = findById(userId, id);
        apply(todo, request);
        return repository.save(todo);
    }

    public void delete(Long userId, Long id) {
        repository.delete(findById(userId, id));
    }

    private void apply(Todo todo, TodoRequest request) {
        todo.setTitle(request.title().trim());
        todo.setDescription(request.description());
        todo.setCompleted(Boolean.TRUE.equals(request.completed()));
    }
}
