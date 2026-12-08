package com.wordmem.mapper;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import com.wordmem.entity.Word;
import org.apache.ibatis.annotations.Delete;
import org.apache.ibatis.annotations.Mapper;
import org.apache.ibatis.annotations.Param;
import org.apache.ibatis.annotations.Select;

import java.util.List;

@Mapper
public interface WordMapper extends BaseMapper<Word> {

    /**
     * 取“从未学习过的”新词：该词本下、当前用户还没有学习记录、按导入顺序取前 N 条
     * 这是每日队列中“新词池”的来源
     */
    @Select("""
            SELECT w.* FROM word w
            WHERE w.book_id = #{bookId}
              AND NOT EXISTS (
                    SELECT 1 FROM user_word_record r
                    WHERE r.user_id = #{userId} AND r.word_id = w.id
              )
            ORDER BY w.sort ASC, w.id ASC
            LIMIT #{limit}
            """)
    List<Word> selectNewWords(@Param("userId") Long userId,
                              @Param("bookId") Long bookId,
                              @Param("limit") int limit);

    /** 统计该词本下当前用户还没学过的新词总数 */
    @Select("""
            SELECT COUNT(*) FROM word w
            WHERE w.book_id = #{bookId}
              AND NOT EXISTS (
                    SELECT 1 FROM user_word_record r
                    WHERE r.user_id = #{userId} AND r.word_id = w.id
              )
            """)
    int countNewWords(@Param("userId") Long userId, @Param("bookId") Long bookId);

    /** 全局搜索单词（只搜官方词本 + 自己的词本） */
    @Select("""
            SELECT w.* FROM word w
            JOIN word_book b ON b.id = w.book_id AND b.deleted = 0
            WHERE (b.type = 1 OR b.user_id = #{userId})
              AND (w.word LIKE CONCAT('%', #{keyword}, '%') OR w.meaning LIKE CONCAT('%', #{keyword}, '%'))
            ORDER BY w.word ASC
            LIMIT 100
            """)
    List<Word> searchGlobal(@Param("userId") Long userId, @Param("keyword") String keyword);

    /**
     * 物理删除某用户所有私有词本下的单词（账号注销用）
     * 必须在删除 word_book 之前执行，否则子查询找不到词本
     */
    @Delete("DELETE FROM word WHERE book_id IN (SELECT id FROM word_book WHERE user_id = #{userId})")
    int physicalDeleteByUserId(@Param("userId") Long userId);
}
