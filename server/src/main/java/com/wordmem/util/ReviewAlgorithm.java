package com.wordmem.util;

import com.wordmem.entity.UserWordRecord;
import lombok.extern.slf4j.Slf4j;

import java.time.LocalDate;
import java.time.temporal.ChronoUnit;

/**
 * ============================================================
 * 【重点一】艾宾浩斯记忆曲线算法（只按“天”计算）
 * ============================================================
 * 复习节点（单位：天）：1 → 2 → 4 → 7 → 15 → 30
 * 全部使用 LocalDate，不含任何分钟/小时节点；
 * 下次复习日 = 学习当天 + N 天，比较时只比较日期本身。
 *
 * stage 字段含义：已消耗的间隔数（也可以理解为“已完成第几次复习”）
 *   stage = 0 → 新词，从未学习
 *   stage = 1 → 已排定 1 天后复习（首次学习完成）
 *   stage = 2 → 已排定 2 天后复习
 *   ……  stage = 6 → 30 天节点已完成，标记掌握
 *
 * 三档交互规则：
 *   认识(1)  ：按预设曲线跳到下一个复习天数
 *   模糊(2)  ：间隔缩短为原间隔的一半（向上取整，最小 1 天），阶段不回退
 *   不认识(3)：重置记忆进度，下次复习 = 1 天后
 * ============================================================
 */
@Slf4j
public final class ReviewAlgorithm {

    /** 艾宾浩斯复习节点（天） */
    public static final int[] REVIEW_NODES = {1, 2, 4, 7, 15, 30};

    /** 曲线末端阶段，达到即视为掌握 */
    public static final int MAX_STAGE = REVIEW_NODES.length;

    private ReviewAlgorithm() {
    }

    /**
     * 首次学习一个新词：排定 1 天后复习
     */
    public static void applyFirstStudy(UserWordRecord record, int result, LocalDate studyDate) {
        record.setFirstStudyDate(studyDate);
        record.setLastReviewDate(studyDate);
        record.setStage(1);
        record.setReviewCount(1);
        record.setMastered(0);
        record.setLastResult(result);
        record.setNextReviewDate(studyDate.plusDays(REVIEW_NODES[0]));
        log.debug("新词首次学习 wordId={} result={} 下次复习={}", record.getWordId(), result, record.getNextReviewDate());
    }

    /**
     * 复习已有记录，按三档结果推进 / 回退记忆阶段
     */
    public static void applyReview(UserWordRecord record, int result, LocalDate studyDate) {
        int stage = record.getStage() == null ? 0 : record.getStage();
        int reviewCount = record.getReviewCount() == null ? 0 : record.getReviewCount();
        // 必须在覆盖 lastReviewDate 之前算出当前间隔：
        // currentGapDays 依赖 "上次复习日 → 本次计划复习日" 的差值，先覆盖会让差值变 0 或负数，
        // 导致"模糊"永远只能拿到理论节点，真实间隔被忽略
        int currentGap = currentGapDays(record, stage);
        record.setLastReviewDate(studyDate);
        record.setReviewCount(reviewCount + 1);
        record.setLastResult(result);

        switch (result) {
            case UserWordRecord.RESULT_KNOW -> {
                // —— 认识：沿预设曲线跳到下一个节点 ——
                if (stage >= MAX_STAGE) {
                    // 曲线走完，保持掌握状态，留一个 30 天的观察点
                    record.setMastered(1);
                    record.setStage(MAX_STAGE);
                    record.setNextReviewDate(studyDate.plusDays(REVIEW_NODES[MAX_STAGE - 1]));
                } else {
                    int nextGap = REVIEW_NODES[stage];      // stage 恰好是“下一个间隔”的下标
                    record.setStage(stage + 1);
                    record.setNextReviewDate(studyDate.plusDays(nextGap));
                    record.setMastered(stage + 1 >= MAX_STAGE ? 1 : 0);
                }
            }
            case UserWordRecord.RESULT_VAGUE -> {
                // —— 模糊：间隔减半，向上取整，最小 1 天；阶段不回退，保证不会越背越倒退 ——
                int nextGap = Math.max(1, (int) Math.ceil(currentGap / 2.0));
                record.setStage(Math.max(1, stage));
                record.setMastered(0);
                record.setNextReviewDate(studyDate.plusDays(nextGap));
            }
            case UserWordRecord.RESULT_UNKNOWN -> {
                // —— 不认识：重置记忆进度，下次复习 1 天后 ——
                record.setStage(1);
                record.setMastered(0);
                record.setNextReviewDate(studyDate.plusDays(REVIEW_NODES[0]));
            }
            default -> throw new IllegalArgumentException("非法的记忆结果: " + result);
        }
        log.debug("复习 wordId={} result={} stage={} 下次复习={}", record.getWordId(), result,
                record.getStage(), record.getNextReviewDate());
    }

    /**
     * 当前间隔天数：
     * 优先用 “上次复习日 → 计划复习日” 的真实天数，
     * 拿不到时回退到曲线中当前阶段对应的标准间隔。
     */
    private static int currentGapDays(UserWordRecord record, int stage) {
        if (record.getLastReviewDate() != null && record.getNextReviewDate() != null) {
            long days = ChronoUnit.DAYS.between(record.getLastReviewDate(), record.getNextReviewDate());
            if (days >= 1) {
                return (int) days;
            }
        }
        int idx = Math.min(Math.max(stage - 1, 0), REVIEW_NODES.length - 1);
        return REVIEW_NODES[idx];
    }

    /**
     * 判断一个词今天是否到期需要复习（严格按日期比较，忽略时分秒）
     */
    public static boolean isDue(UserWordRecord record, LocalDate today) {
        if (record == null || record.getNextReviewDate() == null) {
            return false;
        }
        if (record.getMastered() != null && record.getMastered() == 1) {
            return false;
        }
        return !record.getNextReviewDate().isAfter(today);
    }
}
