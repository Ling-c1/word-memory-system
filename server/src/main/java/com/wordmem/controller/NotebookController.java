package com.wordmem.controller;

import com.wordmem.common.Result;
import com.wordmem.service.NotebookService;
import com.wordmem.util.UserContext;
import com.wordmem.vo.WordCardVO;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.*;

import java.util.List;

/**
 * 【生词本模块】接口
 * ------------------------------------------------------------
 * GET    /api/notebook              生词列表（可选 keyword 搜索）
 * GET    /api/notebook/ids          全部生词 ID（卡片星标用）
 * GET    /api/notebook/count        生词总数
 * POST   /api/notebook/{wordId}     加入生词本（重复加入返回 false，不重复计数）
 * DELETE /api/notebook/{wordId}     移出生词本
 * POST   /api/notebook/{wordId}/reviewed  生词复习 A+B 通过后打卡
 * ------------------------------------------------------------
 * 生词本与艾宾浩斯学习记录完全独立，不会自动进入每日复习池。
 */
@RestController
@RequestMapping("/api/notebook")
@RequiredArgsConstructor
public class NotebookController {

    private final NotebookService notebookService;

    @GetMapping
    public Result<List<WordCardVO>> list(@RequestParam(required = false) String keyword) {
        return Result.ok(notebookService.list(UserContext.getUserId(), keyword));
    }

    @GetMapping("/ids")
    public Result<List<Long>> ids() {
        return Result.ok(notebookService.ids(UserContext.getUserId()));
    }

    @GetMapping("/count")
    public Result<Long> count() {
        return Result.ok(notebookService.count(UserContext.getUserId()));
    }

    @PostMapping("/{wordId}")
    public Result<Boolean> add(@PathVariable Long wordId) {
        return Result.ok(notebookService.add(UserContext.getUserId(), wordId));
    }

    @DeleteMapping("/{wordId}")
    public Result<Void> remove(@PathVariable Long wordId) {
        notebookService.remove(UserContext.getUserId(), wordId);
        return Result.ok();
    }

    @PostMapping("/{wordId}/reviewed")
    public Result<Void> reviewed(@PathVariable Long wordId) {
        notebookService.markReviewed(UserContext.getUserId(), wordId);
        return Result.ok();
    }
}
