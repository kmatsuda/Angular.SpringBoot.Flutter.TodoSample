package com.example.backend.todo;

import com.example.backend.user.AppUserRepository;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.Map;
import java.util.stream.Collectors;

/** TODO の CRUD。すべての操作はサインイン中ユーザーの TODO に限定する */
@Service
@Transactional
public class TodoService {

    private final TodoRepository repository;
    private final AppUserRepository users;
    private final TodoImageRepository images;

    public TodoService(TodoRepository repository, AppUserRepository users, TodoImageRepository images) {
        this.repository = repository;
        this.users = users;
        this.images = images;
    }

    @Transactional(readOnly = true)
    public List<Todo> findAll(Long userId) {
        List<Todo> todos = repository.findAllByUserIdOrderByIdDesc(userId);
        Map<Long, List<Long>> imageIds = images.findRefsByUserId(userId).stream()
                .collect(Collectors.groupingBy(TodoImageRepository.ImageRef::todoId,
                        Collectors.mapping(TodoImageRepository.ImageRef::id, Collectors.toList())));
        todos.forEach(todo -> todo.setImageIds(imageIds.getOrDefault(todo.getId(), List.of())));
        return todos;
    }

    @Transactional(readOnly = true)
    public Todo findById(Long userId, Long id) {
        Todo todo = repository.findByIdAndUserId(id, userId).orElseThrow(() -> new TodoNotFoundException(id));
        todo.setImageIds(images.findIdsByTodoId(id));
        return todo;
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
        Todo todo = findById(userId, id);
        images.deleteAllByTodoId(id);
        repository.delete(todo);
    }

    private void apply(Todo todo, TodoRequest request) {
        todo.setTitle(request.title().trim());
        todo.setDescription(request.description());
        todo.setCompleted(Boolean.TRUE.equals(request.completed()));
    }
}
