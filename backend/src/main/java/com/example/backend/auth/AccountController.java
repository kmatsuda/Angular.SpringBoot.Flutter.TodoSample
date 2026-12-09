package com.example.backend.auth;

import com.example.backend.auth.AuthDtos.ChangeEmailRequest;
import com.example.backend.auth.AuthDtos.ChangePasswordRequest;
import com.example.backend.auth.AuthDtos.ConfirmEmailRequest;
import com.example.backend.auth.AuthDtos.MessageResponse;
import com.example.backend.auth.AuthDtos.TokenInfo;
import com.example.backend.auth.AuthDtos.WithdrawRequest;
import com.example.backend.security.RequestThrottle;
import com.example.backend.security.SessionManager;
import com.example.backend.user.AppUser;
import com.example.backend.user.TokenPurpose;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import jakarta.validation.Valid;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/**
 * アカウント API（サインイン中に使うもの。メールアドレス変更の確認だけはサインイン不要）
 *
 * PUT  /api/account/password                 パスワード変更
 * PUT  /api/account/email                    メールアドレス変更（新しいアドレスに確認メール送信）
 * GET  /api/account/email/confirm/{token}    メールアドレス変更 URL の確認
 * POST /api/account/email/confirm            メールアドレス変更を確定
 * POST /api/account/withdraw                 退会
 */
@RestController
@RequestMapping("/api/account")
public class AccountController {

    private final AccountService accountService;
    private final SessionManager sessionManager;
    private final RequestThrottle throttle;

    public AccountController(AccountService accountService, SessionManager sessionManager, RequestThrottle throttle) {
        this.accountService = accountService;
        this.sessionManager = sessionManager;
        this.throttle = throttle;
    }

    /** 変更後もこのブラウザはサインインしたまま（他のブラウザはサインアウトされる） */
    @PutMapping("/password")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void changePassword(@AuthenticationPrincipal AuthUser user, @Valid @RequestBody ChangePasswordRequest request,
                               HttpServletRequest httpRequest, HttpServletResponse httpResponse) {
        AppUser updated = accountService.changePassword(user.getId(), request.currentPassword(),
                request.newPassword(), request.newPasswordConfirm());
        httpRequest.changeSessionId();
        sessionManager.refresh(updated, httpRequest, httpResponse);
    }

    @PutMapping("/email")
    @ResponseStatus(HttpStatus.ACCEPTED)
    public MessageResponse changeEmail(@AuthenticationPrincipal AuthUser user, @Valid @RequestBody ChangeEmailRequest request,
                                       HttpServletRequest httpRequest) {
        throttle.acquireMailQuota(AccountService.normalizeEmail(request.newEmail()), httpRequest.getRemoteAddr());
        accountService.requestEmailChange(user.getId(), request.newEmail(), request.currentPassword());
        return new MessageResponse("新しいメールアドレスに確認メールを送信しました。メールに記載の URL を開くと変更が完了します。");
    }

    @GetMapping("/email/confirm/{token}")
    public TokenInfo checkEmailChange(@PathVariable String token) {
        return new TokenInfo(accountService.checkToken(token, TokenPurpose.EMAIL_CHANGE));
    }

    @PostMapping("/email/confirm")
    public TokenInfo confirmEmailChange(@Valid @RequestBody ConfirmEmailRequest request) {
        return new TokenInfo(accountService.confirmEmailChange(request.token()).getEmail());
    }

    @PostMapping("/withdraw")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void withdraw(@AuthenticationPrincipal AuthUser user, @Valid @RequestBody WithdrawRequest request,
                         HttpServletRequest httpRequest, HttpServletResponse httpResponse) {
        accountService.withdraw(user.getId(), request.currentPassword());
        sessionManager.signOut(httpRequest, httpResponse);
    }
}
