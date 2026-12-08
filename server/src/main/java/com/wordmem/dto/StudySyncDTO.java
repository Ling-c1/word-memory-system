package com.wordmem.dto;

import jakarta.validation.Valid;
import jakarta.validation.constraints.NotEmpty;
import lombok.Data;

import java.util.List;

/**
 * 离线批量同步入参：App 联网后把本地待同步的学习结果一次性提交
 */
@Data
public class StudySyncDTO {

    @NotEmpty(message = "同步数据不能为空")
    @Valid
    private List<StudySubmitDTO> items;
}
