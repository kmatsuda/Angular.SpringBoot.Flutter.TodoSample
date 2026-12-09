package com.example.backend.user;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.LocalDateTime;
import java.util.Optional;

public interface UserTokenRepository extends JpaRepository<UserToken, Long> {

    Optional<UserToken> findByTokenHashAndPurpose(String tokenHash, TokenPurpose purpose);

    /** 新規登録の確認コード（ユーザーごとに 1 件） */
    Optional<UserToken> findByUserAndPurpose(AppUser user, TokenPurpose purpose);

    /** 同じ用途の古い URL を無効にする（発行し直すとき） */
    @Modifying
    @Query("delete from UserToken t where t.user = :user and t.purpose = :purpose")
    void deleteByUserAndPurpose(@Param("user") AppUser user, @Param("purpose") TokenPurpose purpose);

    @Modifying
    @Query("delete from UserToken t where t.user = :user")
    void deleteByUser(@Param("user") AppUser user);

    /** 定期削除: 期限切れ・使用済みのトークン */
    @Modifying
    @Query("delete from UserToken t where t.expiresAt < :now or t.usedAt is not null")
    int deleteExpiredOrUsed(@Param("now") LocalDateTime now);
}
