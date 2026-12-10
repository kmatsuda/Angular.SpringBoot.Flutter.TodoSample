package com.example.backend.todo;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.List;
import java.util.Optional;

public interface TodoImageRepository extends JpaRepository<TodoImage, Long> {

    /** 画像の id と TODO の id の組（一覧用。画像の中身は読まない） */
    record ImageRef(Long id, Long todoId) {
    }

    @Query("select new com.example.backend.todo.TodoImageRepository$ImageRef(i.id, i.todoId)"
            + " from TodoImage i where i.userId = :userId order by i.id")
    List<ImageRef> findRefsByUserId(@Param("userId") Long userId);

    @Query("select i.id from TodoImage i where i.todoId = :todoId order by i.id")
    List<Long> findIdsByTodoId(@Param("todoId") Long todoId);

    long countByTodoId(Long todoId);

    Optional<TodoImage> findByIdAndTodoIdAndUserId(Long id, Long todoId, Long userId);

    @Modifying
    @Query("delete from TodoImage i where i.id = :id and i.todoId = :todoId and i.userId = :userId")
    int deleteOne(@Param("id") Long id, @Param("todoId") Long todoId, @Param("userId") Long userId);

    /** TODO の削除時 */
    @Modifying
    @Query("delete from TodoImage i where i.todoId = :todoId")
    int deleteAllByTodoId(@Param("todoId") Long todoId);

    /** 退会時 */
    @Modifying
    @Query("delete from TodoImage i where i.userId = :userId")
    int deleteAllByUserId(@Param("userId") Long userId);
}
