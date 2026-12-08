package com.wordmem.util;

import com.wordmem.entity.Word;
import lombok.Data;
import lombok.extern.slf4j.Slf4j;
import org.springframework.web.multipart.MultipartFile;

import java.io.BufferedReader;
import java.io.IOException;
import java.io.InputStreamReader;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;

/**
 * 单词文件解析器：支持 .csv 与 .txt
 * 字段规范：单词,音标,中文释义,例句,例句翻译,图片url
 * 规则：首行若含 “单词/word” 视为表头自动跳过；字段缺失或单词为空的行记为异常行并跳过。
 */
@Slf4j
public class WordImportParser {

    /** 解析结果 */
    @Data
    public static class ParseResult {
        private List<Word> words = new ArrayList<>();
        private List<String> errors = new ArrayList<>();
        private int totalLines;
        private int successCount;
        private int skipCount;
    }

    public static ParseResult parse(MultipartFile file) {
        ParseResult result = new ParseResult();
        String content = readAsText(file);
        if (content == null || content.isBlank()) {
            result.getErrors().add("文件内容为空");
            return result;
        }
        // 去掉 UTF-8 BOM
        if (content.startsWith("\uFEFF")) {
            content = content.substring(1);
        }
        String[] lines = content.split("\\r?\\n");
        int sort = 0;
        boolean firstLine = true;
        for (int i = 0; i < lines.length; i++) {
            String raw = lines[i];
            if (raw == null || raw.trim().isEmpty()) {
                continue;
            }
            result.setTotalLines(result.getTotalLines() + 1);
            if (firstLine) {
                firstLine = false;
                String lower = raw.toLowerCase();
                if (lower.contains("单词") || lower.contains("word") || lower.contains("phonetic")) {
                    continue; // 跳过表头
                }
            }
            List<String> cols = split(raw);
            String word = get(cols, 0);
            if (word.isEmpty()) {
                result.setSkipCount(result.getSkipCount() + 1);
                result.getErrors().add("第 " + (i + 1) + " 行：单词为空，已跳过");
                continue;
            }
            if (word.length() > 60) {
                result.setSkipCount(result.getSkipCount() + 1);
                result.getErrors().add("第 " + (i + 1) + " 行：单词过长，已跳过");
                continue;
            }
            Word w = new Word();
            w.setWord(word);
            w.setPhonetic(get(cols, 1));
            w.setMeaning(get(cols, 2));
            w.setSentence(get(cols, 3));
            w.setSentenceCn(get(cols, 4));
            String img = get(cols, 5);
            w.setImageUrl(img.isEmpty() ? null : img);
            w.setSort(++sort);
            result.getWords().add(w);
            result.setSuccessCount(result.getSuccessCount() + 1);
        }
        return result;
    }

    /** 自动识别 UTF-8 / GBK（Windows 下导出的 csv 常见 GBK） */
    private static String readAsText(MultipartFile file) {
        try {
            byte[] bytes = file.getBytes();
            String utf8 = new String(bytes, StandardCharsets.UTF_8);
            if (utf8.contains("\uFFFD")) {
                return new String(bytes, "GBK");
            }
            return utf8;
        } catch (IOException e) {
            log.error("读取文件失败", e);
            return null;
        }
    }

    /**
     * 切分一行：优先 Tab，其次英文逗号，最后中文逗号。
     * 支持双引号包裹的字段（内部逗号不会被切开）。
     */
    private static List<String> split(String line) {
        char sep = line.contains("\t") ? '\t' : (line.contains(",") ? ',' : (line.contains("，") ? '，' : ','));
        List<String> cols = new ArrayList<>();
        StringBuilder sb = new StringBuilder();
        boolean inQuote = false;
        for (char c : line.toCharArray()) {
            if (c == '"') {
                inQuote = !inQuote;
            } else if (c == sep && !inQuote) {
                cols.add(sb.toString().trim());
                sb.setLength(0);
            } else {
                sb.append(c);
            }
        }
        cols.add(sb.toString().trim());
        return cols;
    }

    private static String get(List<String> cols, int index) {
        if (index >= cols.size()) {
            return "";
        }
        String v = cols.get(index);
        return v == null ? "" : v.trim();
    }

    /** 预览用：给 App 返回前 N 条 */
    public static List<Word> preview(MultipartFile file, int limit) {
        ParseResult r = parse(file);
        return r.getWords().size() > limit ? r.getWords().subList(0, limit) : r.getWords();
    }

    public static BufferedReader reader(MultipartFile file) throws IOException {
        return new BufferedReader(new InputStreamReader(file.getInputStream(), StandardCharsets.UTF_8));
    }
}
