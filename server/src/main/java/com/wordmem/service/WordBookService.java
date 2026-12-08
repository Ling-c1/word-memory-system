package com.wordmem.service;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.baomidou.mybatisplus.extension.plugins.pagination.Page;
import com.wordmem.common.BizException;
import com.wordmem.dto.BookSettingDTO;
import com.wordmem.entity.*;
import com.wordmem.mapper.*;
import com.wordmem.util.WordImportParser;
import com.wordmem.vo.BookVO;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;
import org.springframework.web.multipart.MultipartFile;

import java.time.LocalDate;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

/**
 * 词本服务：词本 CRUD、单词导入、背诵设置
 * 权限约定：官方词本(type=1)所有人可见；自定义词本(type=2)仅创建者可见。
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class WordBookService {

    private final WordBookMapper bookMapper;
    private final WordMapper wordMapper;
    private final UserBookSettingMapper settingMapper;
    private final UserWordRecordMapper recordMapper;
    private final UserWordFavoriteMapper favoriteMapper;

    /* ==================== 词本列表 ==================== */

    /** App 端：官方词本 + 我的词本 */
    public List<BookVO> listForUser(Long userId) {
        List<WordBook> books = bookMapper.selectList(new LambdaQueryWrapper<WordBook>()
                .and(w -> w.eq(WordBook::getType, WordBook.TYPE_OFFICIAL).or().eq(WordBook::getUserId, userId))
                .orderByAsc(WordBook::getType)
                .orderByDesc(WordBook::getCreateTime));
        List<BookVO> list = new ArrayList<>();
        for (WordBook book : books) {
            list.add(toVO(book, userId));
        }
        return list;
    }

    /** 权限校验：可见才能操作 */
    public WordBook getVisibleBook(Long userId, Long bookId) {
        WordBook book = bookMapper.selectById(bookId);
        if (book == null) {
            throw new BizException("词本不存在");
        }
        boolean official = book.getType() != null && book.getType() == WordBook.TYPE_OFFICIAL;
        if (!official && !book.getUserId().equals(userId)) {
            throw new BizException(403, "无权访问该词本");
        }
        return book;
    }

    /** 是否可编辑（官方词本只读） */
    public void assertEditable(Long userId, WordBook book) {
        if (book.getType() != null && book.getType() == WordBook.TYPE_OFFICIAL) {
            throw new BizException("官方词本不可修改");
        }
        if (!book.getUserId().equals(userId)) {
            throw new BizException(403, "无权操作该词本");
        }
    }

    /* ==================== 词本 CRUD ==================== */

    public Long create(Long userId, String name, String description) {
        if (!StringUtils.hasText(name)) {
            throw new BizException("词本名称不能为空");
        }
        WordBook book = new WordBook();
        book.setUserId(userId);
        book.setName(name.trim());
        book.setType(WordBook.TYPE_CUSTOM);
        book.setDescription(description);
        book.setWordCount(0);
        bookMapper.insert(book);
        return book.getId();
    }

    public void rename(Long userId, Long bookId, String name) {
        WordBook book = getVisibleBook(userId, bookId);
        assertEditable(userId, book);
        if (!StringUtils.hasText(name)) {
            throw new BizException("词本名称不能为空");
        }
        WordBook update = new WordBook();
        update.setId(bookId);
        update.setName(name.trim());
        bookMapper.updateById(update);
    }

    @Transactional(rollbackFor = Exception.class)
    public void delete(Long userId, Long bookId) {
        WordBook book = getVisibleBook(userId, bookId);
        assertEditable(userId, book);
        bookMapper.deleteById(bookId);
        wordMapper.delete(new LambdaQueryWrapper<Word>().eq(Word::getBookId, bookId));
        recordMapper.delete(new LambdaQueryWrapper<UserWordRecord>()
                .eq(UserWordRecord::getUserId, userId).eq(UserWordRecord::getBookId, bookId));
        settingMapper.delete(new LambdaQueryWrapper<UserBookSetting>()
                .eq(UserBookSetting::getUserId, userId).eq(UserBookSetting::getBookId, bookId));
    }

    /* ==================== 单词查询与导入 ==================== */

    public Page<Word> pageWords(Long userId, Long bookId, String keyword, long page, long size) {
        getVisibleBook(userId, bookId);
        LambdaQueryWrapper<Word> wrapper = new LambdaQueryWrapper<Word>().eq(Word::getBookId, bookId);
        if (StringUtils.hasText(keyword)) {
            wrapper.and(w -> w.like(Word::getWord, keyword).or().like(Word::getMeaning, keyword));
        }
        wrapper.orderByAsc(Word::getSort).orderByAsc(Word::getId);
        return wordMapper.selectPage(new Page<>(page, size), wrapper);
    }

    /** 仅解析不落库，用于 App 端导入预览 */
    public Map<String, Object> parsePreview(MultipartFile file) {
        WordImportParser.ParseResult r = WordImportParser.parse(file);
        Map<String, Object> map = new HashMap<>();
        map.put("preview", r.getWords().size() > 20 ? r.getWords().subList(0, 20) : r.getWords());
        map.put("totalLines", r.getTotalLines());
        map.put("successCount", r.getSuccessCount());
        map.put("skipCount", r.getSkipCount());
        map.put("errors", r.getErrors().size() > 50 ? r.getErrors().subList(0, 50) : r.getErrors());
        return map;
    }

    /**
     * 导入单词文件生成词本（bookId 为空表示新建自定义词本）
     * 异常行自动跳过并返回原因，不影响其它行入库。
     */
    @Transactional(rollbackFor = Exception.class)
    public Map<String, Object> importFile(Long userId, Long bookId, String bookName, MultipartFile file) {
        if (file == null || file.isEmpty()) {
            throw new BizException("请选择要导入的文件");
        }
        WordImportParser.ParseResult parsed = WordImportParser.parse(file);
        if (parsed.getWords().isEmpty()) {
            throw new BizException("文件解析失败：" + String.join("；", parsed.getErrors()));
        }

        Long targetBookId = bookId;
        if (targetBookId == null) {
            targetBookId = create(userId, StringUtils.hasText(bookName) ? bookName : "我的词本", "本地导入");
        } else {
            WordBook book = getVisibleBook(userId, targetBookId);
            assertEditable(userId, book);
        }

        // 取该词本已有的单词，避免重复导入
        List<Word> exists = wordMapper.selectList(new LambdaQueryWrapper<Word>()
                .eq(Word::getBookId, targetBookId));
        Map<String, Integer> sortMap = new HashMap<>();
        exists.forEach(w -> sortMap.put(w.getWord().toLowerCase(), w.getSort()));

        int maxSort = exists.stream().mapToInt(w -> w.getSort() == null ? 0 : w.getSort()).max().orElse(0);
        int inserted = 0;
        for (Word w : parsed.getWords()) {
            if (sortMap.containsKey(w.getWord().toLowerCase())) {
                parsed.getErrors().add("单词重复已跳过：" + w.getWord());
                continue;
            }
            w.setId(null);
            w.setBookId(targetBookId);
            w.setSort(++maxSort);
            wordMapper.insert(w);
            sortMap.put(w.getWord().toLowerCase(), w.getSort());
            inserted++;
        }
        refreshWordCount(targetBookId);

        Map<String, Object> result = new HashMap<>();
        result.put("bookId", targetBookId);
        result.put("successCount", inserted);
        result.put("skipCount", parsed.getTotalLines() - inserted);
        result.put("errors", parsed.getErrors().size() > 50 ? parsed.getErrors().subList(0, 50) : parsed.getErrors());
        return result;
    }

    public void refreshWordCount(Long bookId) {
        Long count = wordMapper.selectCount(new LambdaQueryWrapper<Word>().eq(Word::getBookId, bookId));
        WordBook update = new WordBook();
        update.setId(bookId);
        update.setWordCount(count == null ? 0 : count.intValue());
        bookMapper.updateById(update);
    }

    /* ==================== 背诵设置 ==================== */

    public UserBookSetting getSetting(Long userId, Long bookId) {
        UserBookSetting setting = settingMapper.selectOne(new LambdaQueryWrapper<UserBookSetting>()
                .eq(UserBookSetting::getUserId, userId).eq(UserBookSetting::getBookId, bookId));
        if (setting == null) {
            // 返回默认设置（不入库，用户保存时才落库）
            setting = new UserBookSetting();
            setting.setUserId(userId);
            setting.setBookId(bookId);
            setting.setDailyNewLimit(20);
            setting.setDailyReviewLimit(100);
            setting.setStudyMode(UserBookSetting.MODE_REVIEW_FIRST);
        }
        return setting;
    }

    public UserBookSetting saveSetting(Long userId, Long bookId, BookSettingDTO dto) {
        getVisibleBook(userId, bookId);
        UserBookSetting setting = settingMapper.selectOne(new LambdaQueryWrapper<UserBookSetting>()
                .eq(UserBookSetting::getUserId, userId).eq(UserBookSetting::getBookId, bookId));
        boolean isNew = setting == null;
        if (isNew) {
            setting = new UserBookSetting();
            setting.setUserId(userId);
            setting.setBookId(bookId);
        }
        setting.setDailyNewLimit(dto.getDailyNewLimit());
        setting.setDailyReviewLimit(dto.getDailyReviewLimit());
        setting.setStudyMode(dto.getStudyMode());
        if (isNew) {
            settingMapper.insert(setting);
        } else {
            settingMapper.updateById(setting);
        }
        return setting;
    }

    /* ==================== 重置学习记录 ==================== */

    /** 重置单个词本的学习记录 */
    public void resetBook(Long userId, Long bookId) {
        getVisibleBook(userId, bookId);
        recordMapper.delete(new LambdaQueryWrapper<UserWordRecord>()
                .eq(UserWordRecord::getUserId, userId).eq(UserWordRecord::getBookId, bookId));
    }

    /* ==================== 管理端：官方词本 ==================== */

    public Page<WordBook> pageOfficial(long page, long size, String keyword) {
        LambdaQueryWrapper<WordBook> wrapper = new LambdaQueryWrapper<WordBook>()
                .eq(WordBook::getType, WordBook.TYPE_OFFICIAL);
        if (StringUtils.hasText(keyword)) {
            wrapper.like(WordBook::getName, keyword);
        }
        wrapper.orderByDesc(WordBook::getCreateTime);
        return bookMapper.selectPage(new Page<>(page, size), wrapper);
    }

    /** 管理员批量上传官方词本（公共词本，所有用户可选） */
    @Transactional(rollbackFor = Exception.class)
    public Map<String, Object> uploadOfficial(String name, String tag, String description, MultipartFile file) {
        if (!StringUtils.hasText(name)) {
            throw new BizException("请填写词本名称");
        }
        WordBook book = new WordBook();
        book.setUserId(0L);
        book.setName(name.trim());
        book.setType(WordBook.TYPE_OFFICIAL);
        book.setTag(tag);
        book.setDescription(description);
        book.setWordCount(0);
        bookMapper.insert(book);

        WordImportParser.ParseResult parsed = WordImportParser.parse(file);
        for (Word w : parsed.getWords()) {
            w.setId(null);
            w.setBookId(book.getId());
            wordMapper.insert(w);
        }
        refreshWordCount(book.getId());

        Map<String, Object> result = new HashMap<>();
        result.put("bookId", book.getId());
        result.put("successCount", parsed.getSuccessCount());
        result.put("skipCount", parsed.getSkipCount());
        result.put("errors", parsed.getErrors().size() > 50 ? parsed.getErrors().subList(0, 50) : parsed.getErrors());
        return result;
    }

    @Transactional(rollbackFor = Exception.class)
    public void deleteOfficial(Long bookId) {
        WordBook book = bookMapper.selectById(bookId);
        if (book == null || book.getType() != WordBook.TYPE_OFFICIAL) {
            throw new BizException("官方词本不存在");
        }
        bookMapper.deleteById(bookId);
        wordMapper.delete(new LambdaQueryWrapper<Word>().eq(Word::getBookId, bookId));
    }

    /* ==================== 工具 ==================== */

    private BookVO toVO(WordBook book, Long userId) {
        BookVO vo = new BookVO();
        vo.setId(book.getId());
        vo.setName(book.getName());
        vo.setType(book.getType());
        vo.setTag(book.getTag());
        vo.setDescription(book.getDescription());
        vo.setCover(book.getCover());
        vo.setWordCount(book.getWordCount());
        vo.setCreateTime(book.getCreateTime());
        vo.setOfficial(book.getType() != null && book.getType() == WordBook.TYPE_OFFICIAL);

        UserBookSetting setting = getSetting(userId, book.getId());
        vo.setDailyNewLimit(setting.getDailyNewLimit());
        vo.setDailyReviewLimit(setting.getDailyReviewLimit());
        vo.setStudyMode(setting.getStudyMode());

        Long learned = recordMapper.selectCount(new LambdaQueryWrapper<UserWordRecord>()
                .eq(UserWordRecord::getUserId, userId).eq(UserWordRecord::getBookId, book.getId()));
        Long mastered = recordMapper.selectCount(new LambdaQueryWrapper<UserWordRecord>()
                .eq(UserWordRecord::getUserId, userId).eq(UserWordRecord::getBookId, book.getId())
                .eq(UserWordRecord::getMastered, 1));
        Long due = recordMapper.selectCount(new LambdaQueryWrapper<UserWordRecord>()
                .eq(UserWordRecord::getUserId, userId).eq(UserWordRecord::getBookId, book.getId())
                .eq(UserWordRecord::getMastered, 0)
                .le(UserWordRecord::getNextReviewDate, LocalDate.now()));
        vo.setLearnedCount(learned == null ? 0 : learned.intValue());
        vo.setMasteredCount(mastered == null ? 0 : mastered.intValue());
        vo.setDueCount(due == null ? 0 : due.intValue());
        return vo;
    }
}
