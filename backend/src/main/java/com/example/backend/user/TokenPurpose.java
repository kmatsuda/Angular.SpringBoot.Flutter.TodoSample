package com.example.backend.user;

/** メールで送るトークンの用途 */
public enum TokenPurpose {
    /** 新規登録（6 桁の確認コード） */
    ACTIVATION,
    /** パスワード再設定 */
    PASSWORD_RESET,
    /** メールアドレス変更の確認 */
    EMAIL_CHANGE
}
