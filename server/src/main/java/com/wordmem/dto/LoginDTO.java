package com.wordmem.dto;

import jakarta.validation.constraints.NotBlank;
import lombok.Data;

/**
 * 登录入参：支持账号密码 / 手机号验证码 两种方式
 */
@Data
public class LoginDTO {

    /** 手机号或用户名 */
    @NotBlank(message = "请输入手机号或用户名")
    private String account;

    /** 密码登录时必填 */
    private String password;

    /** 验证码登录时必填 */
    private String code;

    /** password / code */
    @NotBlank(message = "登录方式不能为空")
    private String type = "password";
}
