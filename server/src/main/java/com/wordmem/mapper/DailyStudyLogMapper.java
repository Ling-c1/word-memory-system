package com.wordmem.mapper;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import com.wordmem.entity.DailyStudyLog;
import org.apache.ibatis.annotations.Insert;
import org.apache.ibatis.annotations.Mapper;
import org.apache.ibatis.annotations.Param;
import org.apache.ibatis.annotations.Select;
import org.apache.ibatis.annotations.Update;

import java.time.LocalDate;

@Mapper
public interface DailyStudyLogMapper extends BaseMapper<DailyStudyLog> {

    /**
     * 【每日学习日志入库】核心 SQL
     * 每完成一次新词/复习提交，就以 (user_id, study_date) 为唯一键做累加：
     * - newInc    ：本次是否算“今日新词”（是 1 / 否 0）
     * - reviewInc ：本次是否算“今日复习单词”（是 1 / 否 0）
     * - timesInc  ：记忆次数，每次提交必加 1
     * - target    ：用户当天设置的复习目标；0 表示本次没带，不覆盖已有值
     * 使用 INSERT ... ON DUPLICATE KEY UPDATE 保证并发下也不会重复插入。
     */
    @Insert("""
            INSERT INTO daily_study_log
                (user_id, study_date, new_word_count, review_word_count, review_times,
                 target_review_count, finish_status, duration_seconds)
            VALUES (#{userId}, #{studyDate}, #{newInc}, #{reviewInc}, #{timesInc},
                    #{target}, 0, #{duration})
            ON DUPLICATE KEY UPDATE
                new_word_count      = new_word_count      + VALUES(new_word_count),
                review_word_count   = review_word_count   + VALUES(review_word_count),
                review_times        = review_times        + VALUES(review_times),
                target_review_count = IF(VALUES(target_review_count) > 0,
                                         VALUES(target_review_count),
                                         target_review_count),
                duration_seconds    = duration_seconds    + VALUES(duration_seconds)
            """)
    int upsertCount(@Param("userId") Long userId,
                    @Param("studyDate") LocalDate studyDate,
                    @Param("newInc") int newInc,
                    @Param("reviewInc") int reviewInc,
                    @Param("timesInc") int timesInc,
                    @Param("target") int target,
                    @Param("duration") int duration);

    /**
     * 只写「当日复习目标」，不动其他统计。
     * 用户在首页 Review 弹窗点「开始复习」时立即调用，保证即使今天一个词都没复习，
     * 后台也能看到他设定的目标。
     */
    @Update("""
            INSERT INTO daily_study_log (user_id, study_date, target_review_count)
            VALUES (#{userId}, #{studyDate}, #{target})
            ON DUPLICATE KEY UPDATE target_review_count = #{target}
            """)
    int upsertTarget(@Param("userId") Long userId,
                     @Param("studyDate") LocalDate studyDate,
                     @Param("target") int target);

    /**
     * 【生词本模块】当天新增生词数 +1。
     * 只有「真正新加入生词本」时才调用（重复加入、移出都不计数），
     * upsertCount 的 INSERT 列表里不含该列，所以复习提交不会把它覆盖成 0。
     */
    @Update("""
            INSERT INTO daily_study_log (user_id, study_date, new_notebook_count)
            VALUES (#{userId}, #{studyDate}, 1)
            ON DUPLICATE KEY UPDATE new_notebook_count = new_notebook_count + 1
            """)
    int upsertNotebookCount(@Param("userId") Long userId, @Param("studyDate") LocalDate studyDate);

    /** 标记当天计划已完成 */
    @Update("""
            INSERT INTO daily_study_log (user_id, study_date, finish_status)
            VALUES (#{userId}, #{studyDate}, 1)
            ON DUPLICATE KEY UPDATE finish_status = 1
            """)
    int markFinish(@Param("userId") Long userId, @Param("studyDate") LocalDate studyDate);

    /** 平台累计背诵次数（所有用户 review_times 之和） */
    @Select("SELECT IFNULL(SUM(review_times), 0) FROM daily_study_log")
    long sumAllReviewTimes();

    /** 指定日期的活跃用户数（当天有学习记录的人数） */
    @Select("SELECT COUNT(DISTINCT user_id) FROM daily_study_log WHERE study_date = #{date}")
    long countActiveUsers(@Param("date") LocalDate date);
}
