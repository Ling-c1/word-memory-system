import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../core/api_client.dart';
import '../core/app_theme.dart';
import '../services/app_update_service.dart';

/**
 * 【App 版本更新】更新弹窗
 * ------------------------------------------------------------------
 * 深色磨砂风格（与首页 Learn / Review 卡片、生词本同一套视觉语言）：
 *   · 标题行：版本号 + 安装包大小；
 *   · 中部：更新日志（按行拆分，最多展示若干行可滚动）；
 *   · 底部：下载进度条 + 「以后再说 / 立即更新」；
 *   · 强制更新时没有「以后再说」，且屏蔽返回键与遮罩点击。
 * 下载完成后自动拉起系统安装器；若没开「安装未知应用」权限，
 * 会跳到系统授权页并提示回来再点一次「立即安装」。
 * ------------------------------------------------------------------
 */
Future<void> showUpdateDialog(
  BuildContext context,
  UpdateInfo info, {
  int currentCode = 0,
}) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierColor: Colors.black.withOpacity(0.62),
    builder: (_) => UpdateDialog(info: info, currentCode: currentCode),
  );
}

class UpdateDialog extends StatefulWidget {
  final UpdateInfo info;
  final int currentCode;

  const UpdateDialog({super.key, required this.info, this.currentCode = 0});

  @override
  State<UpdateDialog> createState() => _UpdateDialogState();
}

class _UpdateDialogState extends State<UpdateDialog> {
  bool _downloading = false;
  bool _ready = false;
  double _progress = 0;
  String? _apkPath;
  String? _error;
  // 已跳过一次授权页就不再自动跳，避免用户回来又被弹去设置
  bool _permissionShown = false;

  Future<void> _startDownload() async {
    setState(() {
      _downloading = true;
      _progress = 0;
      _error = null;
    });
    try {
      final file = await AppUpdateService.download(
        widget.info,
        onProgress: (p) {
          if (mounted) setState(() => _progress = p);
        },
      );
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _ready = true;
        _apkPath = file.path;
      });
      await _install();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _error = e.message;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _error = '下载失败，请检查网络后重试';
      });
    }
  }

  Future<void> _install() async {
    final path = _apkPath;
    if (path == null) return;
    final allowed = await AppUpdateService.canInstall();
    if (!allowed) {
      if (!mounted) return;
      setState(() => _error = '请先允许「安装未知应用」，返回后点下方「立即安装」');
      if (!_permissionShown) {
        _permissionShown = true;
        await AppUpdateService.openInstallPermission();
      }
      return;
    }
    try {
      if (mounted) setState(() => _error = null);
      await AppUpdateService.install(path);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = '无法拉起安装器：$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final info = widget.info;
    final lines = info.changelogLines;
    // 强制更新：不给关闭入口，返回键也拦掉
    final force = info.forceUpdate;

    return PopScope(
      canPop: !force && !_downloading,
      child: Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: EdgeInsets.symmetric(horizontal: 26.w),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24.r),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
            child: Container(
              padding: EdgeInsets.fromLTRB(20.w, 18.h, 20.w, 16.h),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24.r),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xF21E2431), Color(0xF210131C)],
                ),
                border: Border.all(color: Colors.white.withOpacity(0.10)),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF0B0E15).withOpacity(0.45),
                    blurRadius: 30,
                    offset: const Offset(0, 16),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _header(force),
                  SizedBox(height: 14.h),
                  _versionRow(info),
                  if (lines.isNotEmpty) ...[
                    SizedBox(height: 14.h),
                    _changelog(lines),
                  ],
                  SizedBox(height: 14.h),
                  _metaRow(info),
                  if (_downloading) ...[
                    SizedBox(height: 14.h),
                    _progressBar(),
                  ],
                  if (_error != null) ...[
                    SizedBox(height: 12.h),
                    Text(
                      _error!,
                      style: TextStyle(
                        fontSize: 11.5.sp,
                        height: 1.5,
                        color: const Color(0xFFFFB4A8),
                      ),
                    ),
                  ],
                  SizedBox(height: 16.h),
                  _buttons(force),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(bool force) {
    return Row(
      children: [
        Container(
          width: 34.w,
          height: 34.w,
          decoration: BoxDecoration(
            color: AppColors.primary.withOpacity(0.18),
            borderRadius: BorderRadius.circular(12.r),
          ),
          child: Icon(Icons.system_update_alt_rounded,
              size: 19.w, color: const Color(0xFF9EB8FF)),
        ),
        SizedBox(width: 10.w),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text('发现新版本',
                      style: TextStyle(
                          fontSize: 16.sp,
                          fontWeight: FontWeight.w700,
                          color: Colors.white)),
                  if (force) ...[
                    SizedBox(width: 6.w),
                    Container(
                      padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF9F45).withOpacity(0.18),
                        borderRadius: BorderRadius.circular(6.r),
                      ),
                      child: Text('必须更新',
                          style: TextStyle(
                              fontSize: 9.5.sp, color: const Color(0xFFFFC978))),
                    ),
                  ],
                ],
              ),
              SizedBox(height: 2.h),
              Text('下载完成后会自动打开安装界面',
                  style: TextStyle(
                      fontSize: 10.5.sp, color: Colors.white.withOpacity(0.4))),
            ],
          ),
        ),
      ],
    );
  }

  Widget _versionRow(UpdateInfo info) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        // 版本名用 FittedBox 兜底：极端字号 / 长版本号时等比缩小，不会撑破弹窗
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text('v${info.versionName}',
                maxLines: 1,
                style: TextStyle(
                    fontSize: 26.sp,
                    height: 1.0,
                    fontWeight: FontWeight.w800,
                    color: Colors.white)),
          ),
        ),
        SizedBox(width: 8.w),
        Padding(
          padding: EdgeInsets.only(bottom: 3.h),
          child: Text('build ${info.versionCode}',
              style: TextStyle(fontSize: 10.sp, color: Colors.white.withOpacity(0.4))),
        ),
        if (widget.currentCode > 0) ...[
          SizedBox(width: 6.w),
          Padding(
            padding: EdgeInsets.only(bottom: 3.h),
            child: Text('当前 ${widget.currentCode}',
                style:
                    TextStyle(fontSize: 10.sp, color: Colors.white.withOpacity(0.28))),
          ),
        ],
      ],
    );
  }

  Widget _changelog(List<String> lines) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(12.w, 10.h, 12.w, 10.h),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.04),
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: Colors.white.withOpacity(0.06)),
      ),
      child: ConstrainedBox(
        // 更新日志太长时内部滚动，不把弹窗撑破
        constraints: BoxConstraints(maxHeight: 148.h),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final line in lines)
                Padding(
                  padding: EdgeInsets.only(bottom: 6.h),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: EdgeInsets.only(top: 5.h),
                        child: Container(
                          width: 4.w,
                          height: 4.w,
                          decoration: BoxDecoration(
                            color: const Color(0xFF9EB8FF),
                            borderRadius: BorderRadius.circular(2.r),
                          ),
                        ),
                      ),
                      SizedBox(width: 8.w),
                      Expanded(
                        child: Text(
                          line,
                          style: TextStyle(
                            fontSize: 12.sp,
                            height: 1.5,
                            color: Colors.white.withOpacity(0.78),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _metaRow(UpdateInfo info) {
    final sub = Colors.white.withOpacity(0.35);
    return Row(
      children: [
        Icon(Icons.archive_outlined, size: 13, color: sub),
        SizedBox(width: 4.w),
        Text(info.sizeText, style: TextStyle(fontSize: 10.5.sp, color: sub)),
        SizedBox(width: 12.w),
        Icon(Icons.android, size: 13, color: sub),
        SizedBox(width: 4.w),
        Text('Android', style: TextStyle(fontSize: 10.5.sp, color: sub)),
        const Spacer(),
        if (_ready && !_downloading)
          Row(
            children: [
              const Icon(Icons.check_circle, size: 13, color: AppColors.success),
              SizedBox(width: 4.w),
              Text('已下载',
                  style: TextStyle(fontSize: 10.5.sp, color: AppColors.success)),
            ],
          ),
      ],
    );
  }

  Widget _progressBar() {
    final percent = (_progress * 100).clamp(0, 100).toStringAsFixed(0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(4.r),
          child: LinearProgressIndicator(
            value: _progress == 0 ? null : _progress,
            minHeight: 5.h,
            backgroundColor: Colors.white.withOpacity(0.08),
            valueColor: const AlwaysStoppedAnimation(Color(0xFF9EB8FF)),
          ),
        ),
        SizedBox(height: 6.h),
        Row(
          children: [
            Text('正在下载 $percent%',
                style: TextStyle(fontSize: 10.5.sp, color: Colors.white.withOpacity(0.55))),
            const Spacer(),
            Text('请勿退出应用',
                style: TextStyle(fontSize: 10.sp, color: Colors.white.withOpacity(0.3))),
          ],
        ),
      ],
    );
  }

  Widget _buttons(bool force) {
    final primaryLabel = _downloading
        ? '下载中…'
        : (_ready ? '立即安装' : '立即更新');

    return Row(
      children: [
        if (!force) ...[
          Expanded(
            child: SizedBox(
              height: 44.h,
              child: TextButton(
                onPressed: _downloading ? null : () => Navigator.pop(context),
                style: TextButton.styleFrom(
                  foregroundColor: Colors.white.withOpacity(0.55),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.r)),
                ),
                child: Text('以后再说', style: TextStyle(fontSize: 13.sp)),
              ),
            ),
          ),
          SizedBox(width: 10.w),
        ],
        Expanded(
          flex: force ? 1 : 1,
          child: SizedBox(
            height: 44.h,
            child: ElevatedButton(
              onPressed: _downloading
                  ? null
                  : (_ready ? _install : _startDownload),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                disabledBackgroundColor: AppColors.primary.withOpacity(0.4),
                disabledForegroundColor: Colors.white.withOpacity(0.7),
                elevation: 0,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12.r)),
              ),
              child: Text(primaryLabel,
                  style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w600)),
            ),
          ),
        ),
      ],
    );
  }
}
