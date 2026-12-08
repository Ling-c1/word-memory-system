package com.wordmem.controller;

import com.baomidou.mybatisplus.extension.plugins.pagination.Page;
import com.wordmem.common.Result;
import com.wordmem.entity.AppVersion;
import com.wordmem.entity.User;
import com.wordmem.entity.WordBook;
import com.wordmem.service.AdminService;
import com.wordmem.service.AppVersionService;
import com.wordmem.service.WordBookService;
import com.wordmem.vo.DailyLogRowVO;
import com.wordmem.vo.DashboardVO;
import com.wordmem.vo.TrendVO;
import com.wordmem.vo.UserDetailVO;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;

import java.net.URLEncoder;
import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.Map;

/**
 * 管理后台接口（必须 ADMIN 角色，由拦截器统一校验）
 */
@RestController
@RequestMapping("/api/admin")
@RequiredArgsConstructor
public class AdminController {

    private final AdminService adminService;
    private final WordBookService bookService;
    private final AppVersionService appVersionService;

    /* ==================== 用户管理 ==================== */

    @GetMapping("/users")
    public Result<Page<User>> users(@RequestParam(defaultValue = "1") long page,
                                    @RequestParam(defaultValue = "10") long size,
                                    @RequestParam(required = false) String keyword,
                                    @RequestParam(required = false) Integer status) {
        return Result.ok(adminService.pageUsers(page, size, keyword, status));
    }

    @GetMapping("/users/{id}")
    public Result<UserDetailVO> userDetail(@PathVariable Long id) {
        return Result.ok(adminService.userDetail(id));
    }

    /** 禁用 / 启用账号 */
    @PutMapping("/users/{id}/status")
    public Result<Void> updateStatus(@PathVariable Long id, @RequestParam Integer status) {
        adminService.updateStatus(id, status);
        return Result.ok();
    }

    /* ==================== 每日学习记录 ==================== */

    @GetMapping("/study/daily")
    public Result<Page<DailyLogRowVO>> dailyLogs(@RequestParam(required = false) Long userId,
                                                 @RequestParam(required = false) String startDate,
                                                 @RequestParam(required = false) String endDate,
                                                 @RequestParam(defaultValue = "1") long page,
                                                 @RequestParam(defaultValue = "10") long size) {
        return Result.ok(adminService.pageDailyLogs(userId, startDate, endDate, page, size));
    }

    /**
     * 单个用户学习趋势（趋势图数据）
     * GET /api/admin/study/trend?userId=1&days=7
     * 复用 daily_study_log 表，未改动任何表结构
     */
    @GetMapping("/study/trend")
    public Result<TrendVO> userTrend(@RequestParam Long userId,
                                     @RequestParam(defaultValue = "7") Integer days) {
        return Result.ok(adminService.userTrend(userId, days));
    }

    /** 单词学习进度详情 */
    @GetMapping("/study/word")
    public Result<Map<String, Object>> wordDetail(@RequestParam Long userId, @RequestParam Long wordId) {
        return Result.ok(adminService.wordRecordDetail(userId, wordId));
    }

    /** 导出每日学习报表 */
    @GetMapping("/study/export")
    public ResponseEntity<byte[]> export(@RequestParam(required = false) Long userId,
                                         @RequestParam(required = false) String startDate,
                                         @RequestParam(required = false) String endDate) {
        byte[] data = adminService.exportDailyReport(userId, startDate, endDate);
        String filename = URLEncoder.encode("用户每日学习报表.xlsx", StandardCharsets.UTF_8);
        return ResponseEntity.ok()
                .header(HttpHeaders.CONTENT_DISPOSITION, "attachment;filename*=UTF-8''" + filename)
                .contentType(MediaType.APPLICATION_OCTET_STREAM)
                .body(data);
    }

    /* ==================== 数据看板 ==================== */

    @GetMapping("/dashboard")
    public Result<DashboardVO> dashboard() {
        return Result.ok(adminService.dashboard());
    }

    @GetMapping("/dashboard/trend")
    public Result<Map<String, Object>> platformTrend(@RequestParam(defaultValue = "30") Integer days) {
        return Result.ok(adminService.platformTrend(days));
    }

    /* ==================== 官方词库管理 ==================== */

    @GetMapping("/word-books")
    public Result<Page<WordBook>> officialBooks(@RequestParam(defaultValue = "1") long page,
                                                @RequestParam(defaultValue = "10") long size,
                                                @RequestParam(required = false) String keyword) {
        return Result.ok(bookService.pageOfficial(page, size, keyword));
    }

    /** 批量上传官方词本（公共词本，所有用户可见） */
    @PostMapping("/word-books/upload")
    public Result<Map<String, Object>> upload(@RequestParam("file") MultipartFile file,
                                              @RequestParam String name,
                                              @RequestParam(required = false) String tag,
                                              @RequestParam(required = false) String description) {
        return Result.ok(bookService.uploadOfficial(name, tag, description, file));
    }

    @DeleteMapping("/word-books/{id}")
    public Result<Void> deleteBook(@PathVariable Long id) {
        bookService.deleteOfficial(id);
        return Result.ok();
    }

    /* ==================== 【App 版本更新】发布管理 ==================== */

    /** 版本列表（按 versionCode 倒序） */
    @GetMapping("/app-versions")
    public Result<List<AppVersion>> appVersions() {
        return Result.ok(appVersionService.list());
    }

    /**
     * 发布 / 更新一个版本。
     * 按 platform + versionCode 去重：同版本号再次提交就是就地修改（改下载地址、补更新日志）。
     */
    @PostMapping("/app-versions")
    public Result<AppVersion> saveAppVersion(@RequestBody AppVersion body) {
        return Result.ok(appVersionService.save(body));
    }

    @DeleteMapping("/app-versions/{id}")
    public Result<Void> deleteAppVersion(@PathVariable Long id) {
        appVersionService.delete(id);
        return Result.ok();
    }
}
