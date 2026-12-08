package com.wordmem.mapper;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;
import com.wordmem.entity.AppVersion;
import org.apache.ibatis.annotations.Mapper;
import org.apache.ibatis.annotations.Param;
import org.apache.ibatis.annotations.Select;

@Mapper
public interface AppVersionMapper extends BaseMapper<AppVersion> {

    /**
     * 取某平台「已发布」的最高版本。
     * 没发布过任何版本时返回 null，客户端按「无更新」处理。
     */
    @Select("""
            SELECT * FROM app_version
             WHERE platform = #{platform} AND published = 1
             ORDER BY version_code DESC
             LIMIT 1
            """)
    AppVersion selectLatestPublished(@Param("platform") String platform);
}
