package com.example.backend.auth;

import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

/** 認証まわりのリクエスト / レスポンス */
public final class AuthDtos {

    private AuthDtos() {
    }

    /**
     * パスワードの形式: 8〜64 文字の半角英数記号で、英字と数字を両方含む。
     * （BCrypt は 72 バイトまでしか扱えないため、全角文字は受け付けない）
     */
    static final String PASSWORD_PATTERN = "^$|^(?=.*[A-Za-z])(?=.*\\d)[\\x21-\\x7E]{8,64}$";
    static final String PASSWORD_MESSAGE = "パスワードは8〜64文字の半角英数記号で、英字と数字を両方含めてください";

    /** 新規登録（メールアドレス入力） */
    public record RegisterRequest(
            @NotBlank(message = "メールアドレスは必須です")
            @Email(message = "メールアドレスの形式が正しくありません")
            @Size(max = 254, message = "メールアドレスは254文字以内で入力してください")
            String email
    ) {
    }

    /** パスワード再設定メールの送信依頼 */
    public record ForgotPasswordRequest(
            @NotBlank(message = "メールアドレスは必須です")
            @Email(message = "メールアドレスの形式が正しくありません")
            @Size(max = 254, message = "メールアドレスは254文字以内で入力してください")
            String email
    ) {
    }

    /** 新規登録の仕上げ: メールの確認コード + パスワード 2 回入力 */
    public record ActivateRequest(
            @NotBlank(message = "メールアドレスは必須です")
            @Size(max = 254, message = "メールアドレスは254文字以内で入力してください")
            String email,

            @NotBlank(message = "確認コードは必須です")
            @Pattern(regexp = "^$|^\\d{6}$", message = "確認コードは6桁の数字で入力してください")
            String code,

            @NotBlank(message = "パスワードは必須です")
            @Pattern(regexp = PASSWORD_PATTERN, message = PASSWORD_MESSAGE)
            String password,

            @NotBlank(message = "確認用パスワードは必須です")
            String passwordConfirm
    ) {
    }

    /** URL のトークン + パスワード 2 回入力（パスワード再設定） */
    public record SetPasswordRequest(
            @NotBlank(message = "URL が正しくありません")
            String token,

            @NotBlank(message = "パスワードは必須です")
            @Pattern(regexp = PASSWORD_PATTERN, message = PASSWORD_MESSAGE)
            String password,

            @NotBlank(message = "確認用パスワードは必須です")
            String passwordConfirm
    ) {
    }

    /** サインイン */
    public record LoginRequest(
            @NotBlank(message = "メールアドレスは必須です")
            String email,

            @NotBlank(message = "パスワードは必須です")
            String password
    ) {
    }

    /** パスワード変更 */
    public record ChangePasswordRequest(
            @NotBlank(message = "現在のパスワードは必須です")
            String currentPassword,

            @NotBlank(message = "新しいパスワードは必須です")
            @Pattern(regexp = PASSWORD_PATTERN, message = PASSWORD_MESSAGE)
            String newPassword,

            @NotBlank(message = "確認用パスワードは必須です")
            String newPasswordConfirm
    ) {
    }

    /** メールアドレス変更の依頼 */
    public record ChangeEmailRequest(
            @NotBlank(message = "新しいメールアドレスは必須です")
            @Email(message = "メールアドレスの形式が正しくありません")
            @Size(max = 254, message = "メールアドレスは254文字以内で入力してください")
            String newEmail,

            @NotBlank(message = "現在のパスワードは必須です")
            String currentPassword
    ) {
    }

    /** メールアドレス変更の確認 */
    public record ConfirmEmailRequest(
            @NotBlank(message = "URL が正しくありません")
            String token
    ) {
    }

    /** 退会 */
    public record WithdrawRequest(
            @NotBlank(message = "現在のパスワードは必須です")
            String currentPassword
    ) {
    }

    /** サインイン中ユーザーの情報 */
    public record UserResponse(Long id, String email) {
        public static UserResponse of(AuthUser user) {
            return new UserResponse(user.getId(), user.getEmail());
        }
    }

    /** URL の確認結果（画面に表示するメールアドレス） */
    public record TokenInfo(String email) {
    }

    /** 受付結果のメッセージ */
    public record MessageResponse(String message) {
    }
}
