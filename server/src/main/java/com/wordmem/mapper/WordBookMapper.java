package com.wordmem.mapper;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import com.wordmem.entity.WordBook;
import org.apache.ibatis.annotations.Delete;
import org.apache.ibatis.annotations.Mapper;
import org.apache.ibatis.annotations.Param;

@Mapper
public interface WordBookMapper extends BaseMapper<WordBook> {

    /**
     * 物理删除某用户的全部词本
     * 注意：WordBook.deleted 上有 @TableLogic，用 BaseMapper.delete 只会 UPDATE 成已删除，
     * 账号注销必须真正删行，否则库里仍保留用户数据。
     */
    @Delete("DELETE FROM word_book WHERE user_id = #{userId}")
    int physicalDeleteByUserId(@Param("userId") Long userId);
}
