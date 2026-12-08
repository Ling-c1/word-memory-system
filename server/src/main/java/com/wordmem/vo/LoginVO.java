package com.wordmem.vo;

import lombok.AllArgsConstructor;
import lombok.Data;

/**
 * 登录成功返回
 */
@Data
@AllArgsConstructor
public class LoginVO {

    private String token;

    private Long userId;

    private String phone;

    private String nickname;

    private String avatar;

    /** USER / ADMIN */
    private String role;
}
