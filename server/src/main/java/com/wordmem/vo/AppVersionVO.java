package com.wordmem.vo;

import lombok.Data;

/**
 * 【App 版本更新】检查结果。
 * hasUpdate=false 时客户端不做任何提示；为 true 时按 forceUpdate 决定弹窗能否关闭。
 */
@Data
public class AppVersionVO {

    /** 是否有新版本（服务端最高已发布版本 > 客户端 versionCode） */
    private Boolean hasUpdate;

    /** 客户端当前 versionCode（回显，便于排查） */
    private Integer currentCode;

    /** 最新版本号，如 3 */
    private Integer versionCode;

    /** 最新版本名，如 1.3.0 */
    private String versionName;

    /** APK 下载地址 */
    private String downloadUrl;

    /** APK 字节数（客户端显示大小 + 校验完整性） */
    private Long fileSize;

    /** 更新日志 */
    private String changelog;

    /** 是否强制更新（force_update=1 或当前版本低于最低支持版本） */
    private Boolean forceUpdate;

    /** 最低可用版本号 */
    private Integer minSupportedCode;

    /** 发布时间（字符串，前端直接展示） */
    private String publishTime;
}
