package com.example.backend.auth;

import com.example.backend.user.AppUser;
import org.springframework.security.core.CredentialsContainer;
import org.springframework.security.core.GrantedAuthority;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.core.userdetails.UserDetails;

import java.util.Collection;
import java.util.List;

/** サインイン中のユーザー（セッションに保存される Principal） */
public class AuthUser implements UserDetails, CredentialsContainer {

    private final Long id;
    private final String email;
    private String passwordHash;
    private final boolean enabled;
    private final int sessionVersion;

    public AuthUser(AppUser user) {
        this.id = user.getId();
        this.email = user.getEmail();
        this.passwordHash = user.getPasswordHash();
        this.enabled = user.isEnabled();
        this.sessionVersion = user.getSessionVersion();
    }

    public Long getId() { return id; }
    public String getEmail() { return email; }
    public int getSessionVersion() { return sessionVersion; }

    @Override
    public String getUsername() { return email; }

    @Override
    public String getPassword() { return passwordHash; }

    @Override
    public boolean isEnabled() { return enabled; }

    @Override
    public Collection<? extends GrantedAuthority> getAuthorities() {
        return List.of(new SimpleGrantedAuthority("ROLE_USER"));
    }

    /** 認証後はパスワードハッシュをセッションに残さない */
    @Override
    public void eraseCredentials() {
        this.passwordHash = null;
    }
}
