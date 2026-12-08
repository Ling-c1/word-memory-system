package com.wordmem.controller;

import com.wordmem.common.BizException;
import com.wordmem.common.Result;
import com.wordmem.entity.User;
import com.wordmem.mapper.UserMapper;
import com.wordmem.service.AuthService;
import com.wordmem.util.UserContext;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.*;

import java.util.Map;

/**
 * 用户信息接口
 */
@RestController
@RequestMapping("/api/user")
@RequiredArgsConstructor
public class UserController {

    private final UserMapper userMapper;
    private final AuthService authService;

    @GetMapping("/info")
    public Result<User> info() {
        User user = userMapper.selectById(UserContext.getUserId());
        if (user == null) {
            throw new BizException(401, "用户不存在");
        }
        user.setPassword(null);
        return Result.ok(user);
    }

    @PutMapping("/password")
    public Result<Void> changePassword(@RequestBody Map<String, String> body) {
        authService.changePassword(UserContext.getUserId(), body.get("oldPassword"), body.get("newPassword"));
        return Result.ok();
    }

    @PutMapping("/profile")
    public Result<Void> updateProfile(@RequestBody Map<String, String> body) {
        User update = new User();
        update.setId(UserContext.getUserId());
        update.setNickname(body.get("nickname"));
        userMapper.updateById(update);
        return Result.ok();
    }

    /**
     * 注销账号（应用商店上架要求：App 内必须能自行注销）
     * 需要校验密码，注销后该账号全部学习数据不可恢复
     */
    @DeleteMapping("/account")
    public Result<Void> deleteAccount(@RequestBody(required = false) Map<String, String> body) {
        String password = body == null ? null : body.get("password");
        authService.deleteAccount(UserContext.getUserId(), password);
        return Result.ok();
    }
}
