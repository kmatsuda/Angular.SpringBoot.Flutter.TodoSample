package com.example.backend.auth;

import com.example.backend.user.AppUserRepository;
import org.springframework.security.core.userdetails.UserDetailsService;
import org.springframework.security.core.userdetails.UsernameNotFoundException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Spring Security がサインイン時にユーザーを読み込むためのサービス */
@Service
public class AppUserDetailsService implements UserDetailsService {

    private final AppUserRepository users;

    public AppUserDetailsService(AppUserRepository users) {
        this.users = users;
    }

    @Override
    @Transactional(readOnly = true)
    public AuthUser loadUserByUsername(String email) {
        return users.findByEmail(AccountService.normalizeEmail(email))
                .map(AuthUser::new)
                .orElseThrow(() -> new UsernameNotFoundException(email));
    }
}
