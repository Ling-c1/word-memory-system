package com.wordmem.config;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.wordmem.entity.User;
import com.wordmem.mapper.UserMapper;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Component;

/**
 * 启动初始化：自动创建超级管理员账号（已存在则跳过）。
 * 管理员没有注册入口，只能由这里初始化或数据库手动创建。
 */
@Slf4j
@Component
@RequiredArgsConstructor
public class DataInitializer implements ApplicationRunner {

    private final UserMapper userMapper;
    private final PasswordEncoder passwordEncoder;

    @Value("${word-memory.admin.phone}")
    private String adminPhone;

    @Value("${word-memory.admin.password}")
    private String adminPassword;

    @Value("${word-memory.admin.nickname}")
    private String adminNickname;

    @Override
    public void run(ApplicationArguments args) {
        Long count = userMapper.selectCount(new LambdaQueryWrapper<User>().eq(User::getPhone, adminPhone));
        if (count != null && count > 0) {
            log.info("超级管理员已存在，跳过初始化：{}", adminPhone);
            return;
        }
        User admin = new User();
        admin.setPhone(adminPhone);
        admin.setUsername("admin");
        admin.setPassword(passwordEncoder.encode(adminPassword));
        admin.setNickname(adminNickname);
        admin.setRole("ADMIN");
        admin.setStatus(1);
        userMapper.insert(admin);
        log.info("超级管理员初始化完成：{} / {}", adminPhone, adminPassword);
    }
}
