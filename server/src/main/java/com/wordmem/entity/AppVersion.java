package com.wordmem.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.Data;

import java.time.LocalDateTime;

/**
 * 【App 版本更新】发布的客户端版本信息。
 * ------------------------------------------------------------
 * · 客户端启动时带自己的 versionCode 调 /api/app/version，
 *   服务端取同平台 version_code 最大且 published=1 的一条做比较；
 * · force_update=1 时客户端弹「不可关闭」的更新框；
 * · 即使 force_update=0，只要客户端 versionCode < min_supported_code，
 *   也按强制更新处理（旧接口已不兼容的场景）；
 * · download_url 指向 Nginx 的 /download 静态目录，APK 直接放在服务器上。
 * ------------------------------------------------------------
 */
@Data
@TableName("app_version")
public class AppVersion {

    @TableId(type = IdType.AUTO)
    private Long id;

    /** 平台：目前只有 android */
    private String platform;

    /** 版本序号，必须单调递增；客户端与它比较决定是否更新 */
    private Integer versionCode;

    /** 版本名，如 1.3.0 */
    private String versionName;

    /** APK 下载地址（http/https 绝对地址） */
    private String downloadUrl;

    /** 文件字节数，客户端用来显示「xx MB」与校验下载是否完整 */
    private Long fileSize;

    /** 更新日志（换行分隔，客户端按行展示） */
    private String changelog;

    /** 是否强制更新：1 强制 / 0 可跳过 */
    private Integer forceUpdate;

    /** 最低可用版本号：低于它一律强制更新 */
    private Integer minSupportedCode;

    /** 是否发布：0 草稿（不对客户端可见）/ 1 已发布 */
    private Integer published;

    private LocalDateTime createTime;

    private LocalDateTime updateTime;
}
