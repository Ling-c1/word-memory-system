package com.wordmem;

import org.mybatis.spring.annotation.MapperScan;
import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;

/**
 * 英语单词记忆系统 —— 启动类
 */
@SpringBootApplication
@MapperScan("com.wordmem.mapper")
public class WordMemoryApplication {

    public static void main(String[] args) {
        SpringApplication.run(WordMemoryApplication.class, args);
        System.out.println("""
                ============================================================
                  英语单词记忆系统后端启动成功
                  接口地址: http://localhost:8080/api
                  管理后台默认账号: 13800000000 / admin123
                ============================================================
                """);
    }
}
