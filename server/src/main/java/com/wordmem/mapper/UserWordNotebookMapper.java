package com.wordmem.mapper;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import com.wordmem.entity.UserWordNotebook;
import org.apache.ibatis.annotations.Mapper;

/**
 * 【生词本模块】user_word_notebook 数据访问
 */
@Mapper
public interface UserWordNotebookMapper extends BaseMapper<UserWordNotebook> {
}
