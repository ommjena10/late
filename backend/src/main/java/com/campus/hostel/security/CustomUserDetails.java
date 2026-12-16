package com.campus.hostel.security;

import com.campus.hostel.domain.entity.User;
import com.campus.hostel.domain.enums.AppPermissionType;
import com.campus.hostel.domain.enums.RoleName;
import lombok.Getter;
import org.springframework.security.core.GrantedAuthority;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.core.userdetails.UserDetails;

import java.util.ArrayList;
import java.util.Collection;
import java.util.Set;
import java.util.UUID;

@Getter
public class CustomUserDetails implements UserDetails {

    private final UUID userId;
    private final String code;
    private final String passwordHash;
    private final RoleName role;
    private final Long primaryHostelId;
    private final boolean active;
    private final Set<AppPermissionType> permissions;
    private final Collection<? extends GrantedAuthority> authorities;

    public CustomUserDetails(User user, Set<AppPermissionType> permissions) {
        this.userId = user.getId();
        this.code = user.getCode();
        this.passwordHash = user.getPasswordHash();
        this.role = user.getPrimaryRole();
        this.primaryHostelId = user.getPrimaryHostel() != null ? user.getPrimaryHostel().getId() : null;
        this.active = user.isActive();
        this.permissions = permissions;

        Collection<GrantedAuthority> auths = new ArrayList<>();
        auths.add(new SimpleGrantedAuthority("ROLE_" + user.getPrimaryRole().name()));
        for (AppPermissionType perm : permissions) {
            auths.add(new SimpleGrantedAuthority("PERM_" + perm.name()));
        }
        this.authorities = auths;
    }

    @Override
    public String getPassword() {
        return passwordHash;
    }

    @Override
    public String getUsername() {
        return code;
    }

    @Override
    public boolean isEnabled() {
        return active;
    }
}
