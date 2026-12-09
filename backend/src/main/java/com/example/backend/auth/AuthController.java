package com.example.backend.auth;

import com.example.backend.auth.AuthDtos.ActivateRequest;
import com.example.backend.auth.AuthDtos.ForgotPasswordRequest;
import com.example.backend.auth.AuthDtos.LoginRequest;
import com.example.backend.auth.AuthDtos.MessageResponse;
import com.example.backend.auth.AuthDtos.RegisterRequest;
import com.example.backend.auth.AuthDtos.SetPasswordRequest;
import com.example.backend.auth.AuthDtos.TokenInfo;
import com.example.backend.auth.AuthDtos.UserResponse;
import com.example.backend.security.RequestThrottle;
import com.example.backend.security.SessionManager;
import com.example.backend.user.TokenPurpose;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import jakarta.validation.Valid;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.authentication.AuthenticationManager;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.AuthenticationException;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/**
 * 認証 API（サインイン前に使うもの）
 *
 * POST /api/auth/register                  新規登録（6 桁の確認コードをメールで送信）
 * POST /api/auth/activate                  確認コード + パスワード設定 → 有効化してサインイン
 * POST /api/auth/password-reset/request    パスワード再設定メール送信
 * GET  /api/auth/password-reset/{token}    パスワード再設定 URL の確認
 * POST /api/auth/password-reset            新しいパスワードを設定 → サインイン
 * POST /api/auth/login                     サインイン
 * POST /api/auth/logout                    サインアウト（SecurityConfig で設定）
 * GET  /api/auth/me                        サインイン中のユーザー（未サインインなら 204）
 */
@RestController
@RequestMapping("/api/auth")
public class AuthController {

    private final AccountService accountService;
    private final AuthenticationManager authenticationManager;
    private final SessionManager sessionManager;
    private final RequestThrottle throttle;

    public AuthController(AccountService accountService, AuthenticationManager authenticationManager,
                          SessionManager sessionManager, RequestThrottle throttle) {
        this.accountService = accountService;
        this.authenticationManager = authenticationManager;
        this.sessionManager = sessionManager;
        this.throttle = throttle;
    }

    // ---- 新規登録

    @PostMapping("/register")
    @ResponseStatus(HttpStatus.ACCEPTED)
    public MessageResponse register(@Valid @RequestBody RegisterRequest request, HttpServletRequest httpRequest) {
        throttle.acquireMailQuota(AccountService.normalizeEmail(request.email()), httpRequest.getRemoteAddr());
        accountService.register(request.email());
        return new MessageResponse("確認コードをメールで送信しました。メールに記載の 6 桁の確認コードを入力して登録を完了してください。");
    }

    @PostMapping("/activate")
    public UserResponse activate(@Valid @RequestBody ActivateRequest request,
                                 HttpServletRequest httpRequest, HttpServletResponse httpResponse) {
        var user = accountService.activate(request.email(), request.code(), request.password(), request.passwordConfirm());
        return UserResponse.of(sessionManager.signIn(user, httpRequest, httpResponse));
    }

    // ---- パスワード再設定

    @PostMapping("/password-reset/request")
    @ResponseStatus(HttpStatus.ACCEPTED)
    public MessageResponse requestPasswordReset(@Valid @RequestBody ForgotPasswordRequest request,
                                                HttpServletRequest httpRequest) {
        throttle.acquireMailQuota(AccountService.normalizeEmail(request.email()), httpRequest.getRemoteAddr());
        accountService.requestPasswordReset(request.email());
        return new MessageResponse("登録されているメールアドレスであれば、パスワード再設定のご案内を送信しました。");
    }

    @GetMapping("/password-reset/{token}")
    public TokenInfo checkPasswordReset(@PathVariable String token) {
        return new TokenInfo(accountService.checkToken(token, TokenPurpose.PASSWORD_RESET));
    }

    @PostMapping("/password-reset")
    public UserResponse resetPassword(@Valid @RequestBody SetPasswordRequest request,
                                      HttpServletRequest httpRequest, HttpServletResponse httpResponse) {
        var user = accountService.resetPassword(request.token(), request.password(), request.passwordConfirm());
        throttle.loginSucceeded(user.getEmail());
        return UserResponse.of(sessionManager.signIn(user, httpRequest, httpResponse));
    }

    // ---- サインイン

    @PostMapping("/login")
    public UserResponse login(@Valid @RequestBody LoginRequest request,
                              HttpServletRequest httpRequest, HttpServletResponse httpResponse) {
        String email = AccountService.normalizeEmail(request.email());
        String ip = httpRequest.getRemoteAddr();
        throttle.checkLogin(email, ip);

        Authentication auth;
        try {
            auth = authenticationManager.authenticate(
                    UsernamePasswordAuthenticationToken.unauthenticated(email, request.password()));
        } catch (AuthenticationException e) {
            throttle.loginFailed(email, ip);
            throw e;
        }
        throttle.loginSucceeded(email);
        sessionManager.signIn(auth, httpRequest, httpResponse);
        return UserResponse.of((AuthUser) auth.getPrincipal());
    }

    @GetMapping("/me")
    public ResponseEntity<UserResponse> me(@AuthenticationPrincipal AuthUser user) {
        return user == null ? ResponseEntity.noContent().build() : ResponseEntity.ok(UserResponse.of(user));
    }
}
