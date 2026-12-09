package com.example.backend.security;

import com.example.backend.auth.AuthUser;
import com.example.backend.user.AppUser;
import com.example.backend.user.AppUserRepository;
import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.web.filter.OncePerRequestFilter;

import java.io.IOException;
import java.util.Optional;

/**
 * サインイン中のセッションが今も有効かを、リクエストごとに DB で確かめる。
 *
 * - 退会済み・パスワード変更（セッション世代が進んだ）→ セッションを破棄して未サインイン扱い（保護された API は 401）
 * - メールアドレスが変わっていた → セッション内の情報を新しいアドレスに更新
 */
public class SessionValidationFilter extends OncePerRequestFilter {

    private final AppUserRepository users;
    private final SessionManager sessionManager;

    public SessionValidationFilter(AppUserRepository users, SessionManager sessionManager) {
        this.users = users;
        this.sessionManager = sessionManager;
    }

    @Override
    protected void doFilterInternal(HttpServletRequest request, HttpServletResponse response, FilterChain chain)
            throws ServletException, IOException {
        Authentication auth = SecurityContextHolder.getContext().getAuthentication();
        if (auth != null && auth.getPrincipal() instanceof AuthUser principal) {
            Optional<AppUser> user = users.findById(principal.getId());
            if (user.isEmpty() || !user.get().isEnabled()
                    || user.get().getSessionVersion() != principal.getSessionVersion()) {
                sessionManager.invalidate(request);
            } else if (!user.get().getEmail().equals(principal.getEmail())) {
                sessionManager.refresh(user.get(), request, response);
            }
        }
        chain.doFilter(request, response);
    }
}
