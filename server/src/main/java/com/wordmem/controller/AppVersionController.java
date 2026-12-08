package com.wordmem.controller;

import com.wordmem.common.Result;
import com.wordmem.service.AppVersionService;
import com.wordmem.vo.AppVersionVO;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.*;

/**
 * 【App 版本更新】客户端检查接口（免登录，见 WebConfig 白名单 /api/app/**）。
 * ------------------------------------------------------------
 * GET /api/app/version?platform=android&code=3
 *   code 为客户端当前 versionCode（不传按 0 处理，等同首次安装）。
 *   返回 hasUpdate / forceUpdate / downloadUrl / changelog 等，
 *   App 端据此弹「发现新版本」窗口并下载安装。
 * ------------------------------------------------------------
 * 说明：这里只做「打开 App 时查一次」的拉取式更新，不涉及推送通道。
 */
@RestController
@RequestMapping("/api/app")
@RequiredArgsConstructor
public class AppVersionController {

    private final AppVersionService versionService;

    @GetMapping("/version")
    public Result<AppVersionVO> version(@RequestParam(required = false) String platform,
                                        @RequestParam(defaultValue = "0") Integer code) {
        return Result.ok(versionService.check(platform, code == null ? 0 : code));
    }
}
