package com.wordmem.dto;

import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import lombok.Data;

import java.time.LocalDate;

/**
 * 提交单次记忆结果
 */
@Data
public class StudySubmitDTO {

    @NotNull(message = "词本ID不能为空")
    private Long bookId;

    @NotNull(message = "单词ID不能为空")
    private Long wordId;

    /** 1 认识 / 2 模糊 / 3 不认识 */
    @NotNull(message = "记忆结果不能为空")
    @Min(value = 1, message = "记忆结果不合法")
    @Max(value = 3, message = "记忆结果不合法")
    private Integer result;

    /**
     * 学习日期（只到天）。离线补传时由 App 带上当时的日期，
     * 不传则默认今天。绝不使用时分秒。
     */
    private LocalDate studyDate;

    /** 本次停留时长（秒），用于统计，可选 */
    private Integer durationSeconds;

    /**
     * 用户当日设置的复习目标数（首页 Review 弹窗填写，0~500）。
     * 可选：不传或传 0 时不会覆盖后端已记录的目标值。
     */
    @Min(value = 0, message = "复习目标不能小于 0")
    @Max(value = 500, message = "复习目标不能超过 500")
    private Integer targetReviewCount;

    /** App 本地记录ID，仅用于同步去重排查，可为空 */
    private String localId;
}
