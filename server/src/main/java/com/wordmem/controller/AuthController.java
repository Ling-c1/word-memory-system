package com.wordmem.controller;

import com.wordmem.common.Result;
import com.wordmem.dto.LoginDTO;
import com.wordmem.dto.RegisterDTO;
import com.wordmem.service.AuthService;
import com.wordmem.vo.LoginVO;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.*;

import java.util.Map;

/**
 * 认证接口：注册 / 登录 / 验证码（此路径不鉴权）
 */
@RestController
@RequestMapping("/api/auth")
@RequiredArgsConstructor
public class AuthController {

    private final AuthService authService;

    /** App 端登录 */
    @PostMapping("/login")
    public Result<LoginVO> login(@Valid @RequestBody LoginDTO dto) {
        return Result.ok(authService.login(dto));
    }

    /** 管理后台登录（仅管理员） */
    @PostMapping("/admin/login")
    public Result<LoginVO> adminLogin(@Valid @RequestBody LoginDTO dto) {
        return Result.ok(authService.adminLogin(dto));
    }

    /** 注册 */
    @PostMapping("/register")
    public Result<LoginVO> register(@Valid @RequestBody RegisterDTO dto) {
        return Result.ok(authService.register(dto));
    }

    /** 发送验证码（开发环境直接返回固定验证码） */
    @PostMapping("/sms-code")
    public Result<Map<String, String>> smsCode(@RequestBody Map<String, String> body) {
        String code = authService.sendCode(body.get("phone"));
        return Result.ok(Map.of("code", code, "tip", "开发环境固定验证码"));
    }
}
