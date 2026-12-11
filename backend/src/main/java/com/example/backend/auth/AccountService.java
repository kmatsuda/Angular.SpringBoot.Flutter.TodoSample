package com.example.backend.auth;

import com.example.backend.common.ApiException;
import com.example.backend.config.AppProperties;
import com.example.backend.mail.MailService;
import com.example.backend.todo.TodoImageRepository;
import com.example.backend.todo.TodoRepository;
import com.example.backend.user.AppUser;
import com.example.backend.user.AppUserRepository;
import com.example.backend.user.TokenPurpose;
import com.example.backend.user.UserToken;
import com.example.backend.user.UserTokenRepository;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;
import org.springframework.mail.MailException;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.security.SecureRandom;
import java.time.Duration;
import java.time.LocalDateTime;
import java.util.Base64;
import java.util.HexFormat;
import java.util.Locale;

/** ユーザー登録（確認コード）・パスワード変更 / 再設定・メールアドレス変更・退会 */
@Service
@Transactional
public class AccountService {

    private static final Logger log = LoggerFactory.getLogger(AccountService.class);
    private static final SecureRandom RANDOM = new SecureRandom();
    /** 確認コードを間違えられる回数（これに達するとコードを無効にする） */
    static final int MAX_CODE_ATTEMPTS = 5;
    private static final String INVALID_CODE =
            "確認コードが正しくないか、有効期限が切れています。"
                    + "何度も間違えた場合はコードが無効になるので、確認コードを再送してください";
    private static final String INVALID_URL =
            "この URL は無効か、有効期限が切れています。お手数ですが最初から手続きをやり直してください";

    private final AppUserRepository users;
    private final UserTokenRepository tokens;
    private final TodoRepository todos;
    private final TodoImageRepository todoImages;
    private final PasswordEncoder passwordEncoder;
    private final MailService mailService;
    private final AppProperties props;

    public AccountService(AppUserRepository users, UserTokenRepository tokens, TodoRepository todos,
                          TodoImageRepository todoImages, PasswordEncoder passwordEncoder, MailService mailService, AppProperties props) {
        this.users = users;
        this.tokens = tokens;
        this.todos = todos;
        this.todoImages = todoImages;
        this.passwordEncoder = passwordEncoder;
        this.mailService = mailService;
        this.props = props;
    }

    public static String normalizeEmail(String email) {
        return email == null ? "" : email.trim().toLowerCase(Locale.ROOT);
    }

    // ---------------------------------------------------------------- 新規登録

    /**
     * 新規登録: 確認メール（6 桁の確認コード）を送る。
     * 登録済みかどうかを画面から推測されないよう、結果は常に同じ応答にする。
     * 送り直すと、前の確認コードは使えなくなる。
     */
    public void register(String rawEmail) {
        String email = normalizeEmail(rawEmail);
        AppUser user = users.findByEmail(email).orElseGet(() -> users.save(new AppUser(email)));

        if (user.isEnabled()) {
            mailService.sendAlreadyRegistered(email);
            return;
        }
        tokens.deleteByUserAndPurpose(user, TokenPurpose.ACTIVATION);
        String code = newCode();
        tokens.save(new UserToken(user, TokenPurpose.ACTIVATION, codeHash(user, code), null,
                LocalDateTime.now().plus(props.activationExpiry())));
        mailService.sendActivationCode(email, code, props.activationExpiry());
    }

    /**
     * 確認コードとパスワードを受け取ってアカウントを有効化する。
     *
     * 6 桁のコードは総当たりできてしまうため、MAX_CODE_ATTEMPTS 回間違えるとコードを無効にする。
     * 間違えた回数は失敗時にも保存する必要があるので、ApiException ではロールバックしない
     * （このメソッドは、失敗を記録する以外に途中で DB を変更しない）。
     * 登録の有無を推測されないよう、どの失敗も同じメッセージにする。
     */
    @Transactional(noRollbackFor = ApiException.class)
    public AppUser activate(String rawEmail, String code, String password, String passwordConfirm) {
        requireSamePassword(password, passwordConfirm);

        AppUser user = users.findByEmail(normalizeEmail(rawEmail))
                .filter(u -> !u.isEnabled())
                .orElseThrow(AccountService::invalidCode);
        UserToken activation = tokens.findByUserAndPurpose(user, TokenPurpose.ACTIVATION)
                .filter(t -> t.isUsable(LocalDateTime.now()))
                .orElseThrow(AccountService::invalidCode);

        if (!MessageDigest.isEqual(bytes(activation.getTokenHash()), bytes(codeHash(user, code)))) {
            if (activation.recordFailedAttempt() >= MAX_CODE_ATTEMPTS) {
                tokens.delete(activation);
            }
            throw invalidCode();
        }
        user.activate(passwordEncoder.encode(password));
        activation.markUsed(LocalDateTime.now());
        return user;
    }

    // ---------------------------------------------------------------- パスワード再設定

    /**
     * パスワード再設定メールを送る。登録の有無を推測されないよう、
     * 有効なユーザーがいない場合も何もせず同じ応答にする。
     */
    public void requestPasswordReset(String rawEmail) {
        String email = normalizeEmail(rawEmail);
        users.findByEmail(email).filter(AppUser::isEnabled).ifPresent(user -> {
            String token = issueToken(user, TokenPurpose.PASSWORD_RESET, null, props.passwordResetExpiry());
            mailService.sendPasswordReset(email, url("/reset-password", token), props.passwordResetExpiry());
        });
    }

    /** 新しいパスワードを設定する。他のブラウザのセッションは無効になる */
    public AppUser resetPassword(String token, String password, String passwordConfirm) {
        UserToken reset = findUsableToken(token, TokenPurpose.PASSWORD_RESET);
        requireSamePassword(password, passwordConfirm);

        AppUser user = reset.getUser();
        user.changePassword(passwordEncoder.encode(password));
        reset.markUsed(LocalDateTime.now());
        notifyQuietly(() -> mailService.sendPasswordChanged(user.getEmail()));
        return user;
    }

    // ---------------------------------------------------------------- パスワード変更

    /** パスワード変更。他のブラウザのセッションは無効になる */
    public AppUser changePassword(Long userId, String currentPassword, String newPassword, String newPasswordConfirm) {
        AppUser user = requireUser(userId);
        requireCurrentPassword(user, currentPassword);
        requireSamePassword(newPassword, newPasswordConfirm);
        if (currentPassword.equals(newPassword)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "新しいパスワードには現在と異なるものを指定してください");
        }
        user.changePassword(passwordEncoder.encode(newPassword));
        notifyQuietly(() -> mailService.sendPasswordChanged(user.getEmail()));
        return user;
    }

    // ---------------------------------------------------------------- メールアドレス変更

    /** 変更後のアドレスに確認メールを送る（確認されるまでメールアドレスは変わらない） */
    public void requestEmailChange(Long userId, String rawNewEmail, String currentPassword) {
        AppUser user = requireUser(userId);
        requireCurrentPassword(user, currentPassword);
        String newEmail = normalizeEmail(rawNewEmail);
        if (newEmail.equals(user.getEmail())) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "現在と同じメールアドレスです");
        }
        requireEmailAvailable(newEmail, user);

        String token = issueToken(user, TokenPurpose.EMAIL_CHANGE, newEmail, props.emailChangeExpiry());
        mailService.sendEmailChangeConfirmation(newEmail, url("/confirm-email", token), props.emailChangeExpiry());
        String oldEmail = user.getEmail();
        notifyQuietly(() -> mailService.sendEmailChangeRequested(oldEmail, newEmail));
    }

    /** 確認 URL が開かれたらメールアドレスを変更する */
    public AppUser confirmEmailChange(String token) {
        UserToken change = findUsableToken(token, TokenPurpose.EMAIL_CHANGE);
        AppUser user = change.getUser();
        String newEmail = change.getNewEmail();
        requireEmailAvailable(newEmail, user);

        // 同じアドレスで登録途中（未アクティベーション）のユーザーがいれば、本人確認できたこちらを優先して消す
        users.findByEmail(newEmail).filter(other -> !other.isEnabled()).ifPresent(pending -> {
            tokens.deleteByUser(pending);
            users.delete(pending);
            users.flush();
        });
        user.changeEmail(newEmail);
        change.markUsed(LocalDateTime.now());
        return user;
    }

    // ---------------------------------------------------------------- 退会

    /** 退会: TODO（画像も）・トークン・ユーザーをすべて削除する */
    public void withdraw(Long userId, String currentPassword) {
        AppUser user = requireUser(userId);
        requireCurrentPassword(user, currentPassword);
        String email = user.getEmail();

        todoImages.deleteAllByUserId(user.getId());
        todos.deleteAllByUserId(user.getId());
        tokens.deleteByUser(user);
        users.delete(user);
        notifyQuietly(() -> mailService.sendWithdrawn(email));
    }

    // ---------------------------------------------------------------- トークン

    /** トークンが有効か確認し、画面に表示するメールアドレスを返す */
    @Transactional(readOnly = true)
    public String checkToken(String token, TokenPurpose purpose) {
        UserToken t = findUsableToken(token, purpose);
        return purpose == TokenPurpose.EMAIL_CHANGE ? t.getNewEmail() : t.getUser().getEmail();
    }

    /** トークンを発行する。同じ用途の古い URL は無効にする */
    private String issueToken(AppUser user, TokenPurpose purpose, String newEmail, Duration expiry) {
        tokens.deleteByUserAndPurpose(user, purpose);
        String token = newToken();
        tokens.save(new UserToken(user, purpose, sha256(token), newEmail, LocalDateTime.now().plus(expiry)));
        return token;
    }

    private UserToken findUsableToken(String token, TokenPurpose purpose) {
        return tokens.findByTokenHashAndPurpose(sha256(token == null ? "" : token), purpose)
                .filter(t -> t.isUsable(LocalDateTime.now()))
                .orElseThrow(() -> new ApiException(HttpStatus.BAD_REQUEST, INVALID_URL));
    }

    // ---------------------------------------------------------------- 共通

    private AppUser requireUser(Long userId) {
        return users.findById(userId)
                .orElseThrow(() -> new ApiException(HttpStatus.UNAUTHORIZED, "ユーザーが見つかりません"));
    }

    private void requireCurrentPassword(AppUser user, String currentPassword) {
        if (!passwordEncoder.matches(currentPassword, user.getPasswordHash())) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "現在のパスワードが正しくありません");
        }
    }

    private void requireEmailAvailable(String email, AppUser self) {
        users.findByEmail(email)
                .filter(other -> other.isEnabled() && !other.getId().equals(self.getId()))
                .ifPresent(other -> {
                    throw new ApiException(HttpStatus.BAD_REQUEST, "このメールアドレスはすでに使用されています");
                });
    }

    private static void requireSamePassword(String password, String confirm) {
        if (!password.equals(confirm)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "パスワードと確認用パスワードが一致しません");
        }
    }

    private String url(String path, String token) {
        return props.frontendBaseUrl() + path + "?token=" + token;
    }

    /** お知らせメールは送れなくても本来の処理を取り消さない */
    private static void notifyQuietly(Runnable send) {
        try {
            send.run();
        } catch (MailException e) {
            log.warn("お知らせメールを送信できませんでした", e);
        }
    }

    private static ApiException invalidCode() {
        return new ApiException(HttpStatus.BAD_REQUEST, INVALID_CODE);
    }

    /** 確認コード: 000000〜999999 */
    private static String newCode() {
        return "%06d".formatted(RANDOM.nextInt(1_000_000));
    }

    /**
     * 確認コードのハッシュ。コードは他のユーザーと重なりうるので、ユーザー ID と組み合わせて
     * token_hash 列（一意制約）の値が重ならないようにする。
     */
    private static String codeHash(AppUser user, String code) {
        return sha256("activation:" + user.getId() + ":" + (code == null ? "" : code));
    }

    private static byte[] bytes(String value) {
        return value.getBytes(StandardCharsets.UTF_8);
    }

    /** URL に載せるランダムなトークン（256 bit） */
    private static String newToken() {
        byte[] bytes = new byte[32];
        RANDOM.nextBytes(bytes);
        return Base64.getUrlEncoder().withoutPadding().encodeToString(bytes);
    }

    private static String sha256(String value) {
        try {
            byte[] digest = MessageDigest.getInstance("SHA-256").digest(value.getBytes(StandardCharsets.UTF_8));
            return HexFormat.of().formatHex(digest);
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException(e);
        }
    }
}
