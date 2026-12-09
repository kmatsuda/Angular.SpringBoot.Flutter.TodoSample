package com.example.backend.user;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;

import java.util.Optional;

public interface AppUserRepository extends JpaRepository<AppUser, Long> {

    Optional<AppUser> findByEmail(String email);

    /** 定期削除: 有効なトークンが残っていない未アクティベーションのユーザー（登録 URL の期限切れ） */
    @Modifying
    @Query("delete from AppUser u where u.enabled = false and not exists (select t.id from UserToken t where t.user = u)")
    int deleteUnactivatedWithoutTokens();
}
