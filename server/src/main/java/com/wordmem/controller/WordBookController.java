package com.wordmem.controller;

import com.baomidou.mybatisplus.extension.plugins.pagination.Page;
import com.wordmem.common.Result;
import com.wordmem.dto.BookSettingDTO;
import com.wordmem.entity.UserBookSetting;
import com.wordmem.entity.Word;
import com.wordmem.service.WordBookService;
import com.wordmem.util.UserContext;
import com.wordmem.vo.BookVO;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;

import java.util.List;
import java.util.Map;

/**
 * 词本接口（App 端）
 */
@RestController
@RequestMapping("/api/word-books")
@RequiredArgsConstructor
public class WordBookController {

    private final WordBookService bookService;

    /** 官方词本 + 我的词本 */
    @GetMapping
    public Result<List<BookVO>> list() {
        return Result.ok(bookService.listForUser(UserContext.getUserId()));
    }

    /** 新建空词本 */
    @PostMapping
    public Result<Long> create(@RequestBody Map<String, String> body) {
        return Result.ok(bookService.create(UserContext.getUserId(), body.get("name"), body.get("description")));
    }

    @PutMapping("/{id}")
    public Result<Void> rename(@PathVariable Long id, @RequestBody Map<String, String> body) {
        bookService.rename(UserContext.getUserId(), id, body.get("name"));
        return Result.ok();
    }

    @DeleteMapping("/{id}")
    public Result<Void> delete(@PathVariable Long id) {
        bookService.delete(UserContext.getUserId(), id);
        return Result.ok();
    }

    /** 词本内搜索单词（分页） */
    @GetMapping("/{id}/words")
    public Result<Page<Word>> words(@PathVariable Long id,
                                    @RequestParam(required = false) String keyword,
                                    @RequestParam(defaultValue = "1") long page,
                                    @RequestParam(defaultValue = "50") long size) {
        return Result.ok(bookService.pageWords(UserContext.getUserId(), id, keyword, page, size));
    }

    /** 导入预览（不落库） */
    @PostMapping("/import/preview")
    public Result<Map<String, Object>> preview(@RequestParam("file") MultipartFile file) {
        return Result.ok(bookService.parsePreview(file));
    }

    /** 导入单词文件，生成 / 追加自定义词本 */
    @PostMapping("/import")
    public Result<Map<String, Object>> importFile(@RequestParam("file") MultipartFile file,
                                                  @RequestParam(required = false) Long bookId,
                                                  @RequestParam(required = false) String name) {
        return Result.ok(bookService.importFile(UserContext.getUserId(), bookId, name, file));
    }

    /** 读取背诵设置 */
    @GetMapping("/{id}/settings")
    public Result<UserBookSetting> getSetting(@PathVariable Long id) {
        return Result.ok(bookService.getSetting(UserContext.getUserId(), id));
    }

    /** 保存背诵设置（新词、复习上限独立） */
    @PutMapping("/{id}/settings")
    public Result<UserBookSetting> saveSetting(@PathVariable Long id, @Valid @RequestBody BookSettingDTO dto) {
        return Result.ok(bookService.saveSetting(UserContext.getUserId(), id, dto));
    }

    /** 重置该词本学习记录 */
    @PostMapping("/{id}/reset")
    public Result<Void> reset(@PathVariable Long id) {
        bookService.resetBook(UserContext.getUserId(), id);
        return Result.ok();
    }
}
