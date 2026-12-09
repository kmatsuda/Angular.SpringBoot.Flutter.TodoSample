package com.example.backend.todo;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.List;
import java.util.Optional;

public interface TodoRepository extends JpaRepository<Todo, Long> {

    /** ユーザーの TODO 一覧（新しい順） */
    List<Todo> findAllByUserIdOrderByIdDesc(Long userId);

    /** 他のユーザーの TODO は見つからない扱いにする */
    Optional<Todo> findByIdAndUserId(Long id, Long userId);

    /** 退会時: ユーザーの TODO をすべて削除 */
    @Modifying
    @Query("delete from Todo t where t.user.id = :userId")
    int deleteAllByUserId(@Param("userId") Long userId);
}
