package com.wordmem.service;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.wordmem.entity.AppVersion;
import com.wordmem.mapper.AppVersionMapper;
import com.wordmem.vo.AppVersionVO;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;

import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.util.List;

/**
 * 【App 版本更新】版本发布与检查。
 * ------------------------------------------------------------
 * 客户端流程（启动时执行一次）：
 *   1) 读本机 versionCode（原生 MethodChannel）；
 *   2) GET /api/app/version?platform=android&code=3（免登录）；
 *   3) hasUpdate=true 弹窗 → 下载 APK → 拉起系统安装器。
 * 服务端只负责「告诉客户端最新版本是什么」，不做长连接与推送。
 * ------------------------------------------------------------
 */
@Service
@RequiredArgsConstructor
public class AppVersionService {

    private final AppVersionMapper versionMapper;

    private static final DateTimeFormatter DATE_TIME = DateTimeFormatter.ofPattern("yyyy-MM-dd HH:mm");

    /**
     * 版本检查。
     * 没有发布过任何版本时返回 hasUpdate=false，客户端静默跳过。
     */
    public AppVersionVO check(String platform, int currentCode) {
        String p = StringUtils.hasText(platform) ? platform : "android";
        AppVersionVO vo = new AppVersionVO();
        vo.setHasUpdate(false);
        vo.setCurrentCode(currentCode);

        AppVersion latest = versionMapper.selectLatestPublished(p);
        if (latest == null) return vo;

        vo.setVersionCode(latest.getVersionCode());
        vo.setVersionName(latest.getVersionName());
        vo.setDownloadUrl(latest.getDownloadUrl());
        vo.setFileSize(latest.getFileSize());
        vo.setChangelog(latest.getChangelog());
        vo.setMinSupportedCode(latest.getMinSupportedCode());
        vo.setPublishTime(latest.getUpdateTime() == null
                ? null
                : latest.getUpdateTime().format(DATE_TIME));

        boolean newer = latest.getVersionCode() != null && latest.getVersionCode() > currentCode;
        boolean belowMin = latest.getMinSupportedCode() != null && currentCode < latest.getMinSupportedCode();
        // 只有「确实有更新」时才可能强制；已经是最新版不该弹窗
        vo.setHasUpdate(newer);
        vo.setForceUpdate(newer && (belowMin || intOf(latest.getForceUpdate()) == 1));
        return vo;
    }

    /* ==================== 后台：版本发布管理 ==================== */

    public List<AppVersion> list() {
        return versionMapper.selectList(new LambdaQueryWrapper<AppVersion>()
                .orderByDesc(AppVersion::getVersionCode));
    }

    /**
     * 新增或更新一个版本（按 platform + version_code 去重）。
     * 传入的 versionCode 已存在时就地更新，方便改了下载地址 / 更新日志后重发。
     */
    @Transactional
    public AppVersion save(AppVersion input) {
        if (!StringUtils.hasText(input.getPlatform())) input.setPlatform("android");
        if (input.getVersionCode() == null || input.getVersionCode() <= 0) {
            throw new IllegalArgumentException("versionCode 必须是正整数");
        }
        if (!StringUtils.hasText(input.getVersionName())) {
            throw new IllegalArgumentException("versionName 不能为空");
        }
        if (!StringUtils.hasText(input.getDownloadUrl())) {
            throw new IllegalArgumentException("下载地址不能为空");
        }
        if (input.getPublished() == null) input.setPublished(1);
        if (input.getForceUpdate() == null) input.setForceUpdate(0);
        if (input.getMinSupportedCode() == null) input.setMinSupportedCode(0);

        AppVersion exist = versionMapper.selectOne(new LambdaQueryWrapper<AppVersion>()
                .eq(AppVersion::getPlatform, input.getPlatform())
                .eq(AppVersion::getVersionCode, input.getVersionCode())
                .last("LIMIT 1"));

        if (exist == null) {
            versionMapper.insert(input);
            return input;
        }
        input.setId(exist.getId());
        input.setCreateTime(exist.getCreateTime());
        input.setUpdateTime(LocalDateTime.now());
        versionMapper.updateById(input);
        return input;
    }

    public void delete(Long id) {
        versionMapper.deleteById(id);
    }

    private int intOf(Integer v) {
        return v == null ? 0 : v;
    }
}
