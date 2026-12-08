package com.wordmem.dto;

import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import lombok.Data;

/**
 * 词本背诵设置入参（新词、复习上限互相独立）
 */
@Data
public class BookSettingDTO {

    /** 每日新词上限 1~200 */
    @NotNull(message = "请设置每日新词上限")
    @Min(value = 1, message = "每日新词上限不能小于 1")
    @Max(value = 200, message = "每日新词上限不能超过 200")
    private Integer dailyNewLimit;

    /** 每日复习上限 0~500 */
    @NotNull(message = "请设置每日复习上限")
    @Min(value = 0, message = "每日复习上限不能小于 0")
    @Max(value = 500, message = "每日复习上限不能超过 500")
    private Integer dailyReviewLimit;

    /** 1 复习优先 / 2 新词优先 */
    @NotNull(message = "请选择队列模式")
    @Min(value = 1, message = "队列模式不合法")
    @Max(value = 2, message = "队列模式不合法")
    private Integer studyMode;
}
