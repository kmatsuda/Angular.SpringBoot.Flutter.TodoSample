package com.example.backend.security;

import com.example.backend.auth.AuthUser;
import com.example.backend.user.AppUser;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.context.SecurityContext;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.security.core.context.SecurityContextHolderStrategy;
import org.springframework.security.web.authentication.logout.SecurityContextLogoutHandler;
import org.springframework.security.web.context.SecurityContextRepository;
import org.springframework.security.web.csrf.CsrfTokenRepository;
import org.springframework.stereotype.Component;

/** セッションへのサインイン状態の保存・更新・破棄 */
@Component
public class SessionManager {

    private final SecurityContextRepository securityContextRepository;
    private final CsrfTokenRepository csrfTokenRepository;
    private final SecurityContextHolderStrategy contextHolder = SecurityContextHolder.getContextHolderStrategy();

    public SessionManager(SecurityContextRepository securityContextRepository, CsrfTokenRepository csrfTokenRepository) {
        this.securityContextRepository = securityContextRepository;
        this.csrfTokenRepository = csrfTokenRepository;
    }

    /**
     * サインインする。セッション固定攻撃対策としてセッション ID を変え、CSRF トークンも作り直させる。
     */
    public void signIn(Authentication auth, HttpServletRequest request, HttpServletResponse response) {
        if (request.getSession(false) != null) {
            request.changeSessionId();
        }
        save(auth, request, response);
        csrfTokenRepository.saveToken(null, request, response);
    }

    /** DB のユーザー情報でサインインする（パスワード設定・再設定の直後など） */
    public AuthUser signIn(AppUser user, HttpServletRequest request, HttpServletResponse response) {
        AuthUser principal = principalOf(user);
        signIn(authenticationOf(principal), request, response);
        return principal;
    }

    /** サインイン中の情報（メールアドレス・セッション世代）を DB の内容に合わせて更新する */
    public AuthUser refresh(AppUser user, HttpServletRequest request, HttpServletResponse response) {
        AuthUser principal = principalOf(user);
        save(authenticationOf(principal), request, response);
        return principal;
    }

    /** サインアウトする（セッション破棄・CSRF トークン削除） */
    public void signOut(HttpServletRequest request, HttpServletResponse response) {
        new SecurityContextLogoutHandler().logout(request, response, contextHolder.getContext().getAuthentication());
        csrfTokenRepository.saveToken(null, request, response);
    }

    /** セッションだけを破棄する（CSRF トークンは残す。SessionValidationFilter から使う） */
    public void invalidate(HttpServletRequest request) {
        var session = request.getSession(false);
        if (session != null) {
            session.invalidate();
        }
        contextHolder.clearContext();
    }

    private void save(Authentication auth, HttpServletRequest request, HttpServletResponse response) {
        SecurityContext context = contextHolder.createEmptyContext();
        context.setAuthentication(auth);
        contextHolder.setContext(context);
        securityContextRepository.saveContext(context, request, response);
    }

    private static AuthUser principalOf(AppUser user) {
        AuthUser principal = new AuthUser(user);
        principal.eraseCredentials();
        return principal;
    }

    private static Authentication authenticationOf(AuthUser principal) {
        return UsernamePasswordAuthenticationToken.authenticated(principal, null, principal.getAuthorities());
    }
}
