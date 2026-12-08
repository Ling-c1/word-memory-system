import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:path_provider/path_provider.dart';

import '../core/api_client.dart';
import '../core/app_theme.dart';
import '../core/legal_text.dart';
import '../db/local_store.dart';
import '../services/app_update_service.dart';
import '../services/audio_service.dart';
import '../services/study_service.dart';
import '../widgets/update_dialog.dart';
import 'legal_doc_page.dart';
import 'login_page.dart';

/// 我的：主题、同步、备份导出、重置、退出
class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  int _pending = 0;
  bool _syncing = false;

  // 【App 版本更新】手动「检查更新」用
  bool _checkingUpdate = false;
  int _appCode = 0;

  @override
  void initState() {
    super.initState();
    _pending = LocalStore.pendingCount;
    _loadVersion();
  }

  /// 读本机 versionCode 与版本名（原生通道；非 Android 环境取不到就显示 —）
  Future<void> _loadVersion() async {
    final code = await AppUpdateService.installedVersionCode();
    if (!mounted) return;
    setState(() => _appCode = code);
  }

  /// 【App 版本更新】手动检查：无论启动时是否查过都重新查一次
  Future<void> _checkUpdate() async {
    setState(() => _checkingUpdate = true);
    final info = await AppUpdateService.checkManually();
    if (!mounted) return;
    setState(() => _checkingUpdate = false);
    if (info == null) {
      _toast('已是最新版本（build $_appCode）');
      return;
    }
    await showUpdateDialog(context, info, currentCode: _appCode);
  }

  Future<void> _sync() async {
    setState(() => _syncing = true);
    try {
      final count = await SyncService.pushPending();
      await SyncService.pullAll();
      if (!mounted) return;
      setState(() => _pending = LocalStore.pendingCount);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(count > 0 ? '已同步 $count 条记录' : '数据已是最新')));
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  /// 导出全部自定义词本为 csv 备份
  Future<void> _exportBackup() async {
    final books = LocalStore.books();
    if (books.isEmpty) {
      _toast('还没有词本可以导出');
      return;
    }
    try {
      final dir = await getApplicationDocumentsDirectory();
      final backupDir = Directory('${dir.path}/word_memory_backup');
      if (!backupDir.existsSync()) {
        backupDir.createSync(recursive: true);
      }
      var count = 0;
      for (final book in books) {
        final words = LocalStore.wordsOfBook(book.id);
        if (words.isEmpty) continue;
        final sb = StringBuffer('单词,音标,中文释义,例句,例句翻译,图片url\n');
        for (final w in words) {
          sb.writeln([
            _csvCell(w.word),
            _csvCell(w.phonetic),
            _csvCell(w.meaning),
            _csvCell(w.sentence),
            _csvCell(w.sentenceCn),
            _csvCell(w.imageUrl ?? ''),
          ].join(','));
        }
        final name = book.name.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_');
        final file = File('${backupDir.path}/$name.csv');
        await file.writeAsString(sb.toString(), flush: true);
        count++;
      }
      if (!mounted) return;
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('导出完成'),
          content: Text('已导出 $count 个词本到：\n${backupDir.path}\n\n'
              '把文件拷到手机其它目录后，可通过「导入词本」恢复。'),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('好的'))],
        ),
      );
    } catch (e) {
      _toast('导出失败：$e');
    }
  }

  String _csvCell(String v) {
    if (v.contains(',') || v.contains('"') || v.contains('\n')) {
      return '"${v.replaceAll('"', '""')}"';
    }
    return v;
  }

  Future<void> _resetAll() async {
    final first = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('重置全部学习记录'),
        content: const Text('所有词本的艾宾浩斯进度、复习计划都会被清空，且无法恢复。确定继续吗？'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('继续', style: TextStyle(color: AppColors.danger)),
          ),
        ],
      ),
    );
    if (first != true) return;
    // 二次确认
    if (!mounted) return;
    final second = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('再次确认'),
        content: const Text('真的要清空全部学习记录吗？此操作不可撤销。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('我再想想')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('确认清空', style: TextStyle(color: AppColors.danger)),
          ),
        ],
      ),
    );
    if (second != true) return;
    await StudyService.resetAll();
    if (!mounted) return;
    _toast('已重置全部学习记录');
  }

  Future<void> _changePassword() async {
    final oldCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('修改密码'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: oldCtrl, obscureText: true, decoration: const InputDecoration(labelText: '原密码')),
            TextField(controller: newCtrl, obscureText: true, decoration: const InputDecoration(labelText: '新密码（至少 6 位）')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          TextButton(
            onPressed: () async {
              try {
                await Api.put('/user/password', data: {
                  'oldPassword': oldCtrl.text,
                  'newPassword': newCtrl.text,
                });
                if (!ctx.mounted) return;
                Navigator.pop(ctx);
                _toast('密码修改成功');
              } on ApiException catch (e) {
                _toast(e.message);
              }
            },
            child: const Text('保存'),
          ),
        ],
      ),
    );
  }

  Future<void> _logout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('退出登录'),
        content: const Text('退出后本地缓存的词本仍会保留，重新登录可继续使用。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('退出')),
        ],
      ),
    );
    if (ok != true) return;
    await LocalStore.clearLogin();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginPage()),
      (route) => false,
    );
  }

  /// 注销账号：应用商店强制要求 App 内可自助注销，需密码确认并二次提示数据不可恢复
  Future<void> _deleteAccount() async {
    final pwdCtrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('注销账号'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('注销后，你的账号、词本、学习记录、每日统计将被永久删除且无法恢复。',
                style: TextStyle(height: 1.6)),
            SizedBox(height: 12.h),
            TextField(
              controller: pwdCtrl,
              obscureText: true,
              decoration: const InputDecoration(labelText: '输入登录密码以确认'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('确认注销', style: TextStyle(color: AppColors.danger)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await Api.delete('/user/account', data: {'password': pwdCtrl.text});
      // 服务端删除成功后，清理本地缓存与登录态
      await LocalStore.clearStudyData();
      await LocalStore.clearLogin();
      if (!mounted) return;
      _toast('账号已注销');
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginPage()),
        (route) => false,
      );
    } on ApiException catch (e) {
      _toast(e.message);
    }
  }

  void _openDoc(String title, String content) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => LegalDocPage(title: title, content: content)),
    );
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final sub = AppTheme.subText(context);
    final dark = Theme.of(context).brightness == Brightness.dark;

    return ListView(
      padding: EdgeInsets.fromLTRB(18.w, 10.h, 18.w, 118.h),
      children: [
        Row(
          children: [
            Container(
              width: 54.w,
              height: 54.w,
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [AppColors.primary, AppColors.primaryDark]),
                borderRadius: BorderRadius.circular(17.r),
              ),
              child: Center(
                child: Text(
                  LocalStore.nickname.isNotEmpty ? LocalStore.nickname.substring(0, 1) : 'U',
                  style: TextStyle(fontSize: 22.sp, color: Colors.white, fontWeight: FontWeight.w700),
                ),
              ),
            ),
            SizedBox(width: 14.w),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(LocalStore.nickname, style: TextStyle(fontSize: 17.sp, fontWeight: FontWeight.w600)),
                SizedBox(height: 3.h),
                Text(LocalStore.phone, style: TextStyle(fontSize: 12.sp, color: sub)),
              ],
            ),
          ],
        ),
        SizedBox(height: 20.h),
        _group([
          // 【跟随系统深浅模式】开 / 关都持久化；关掉时保留当前观感，不会突然跳色
          SwitchListTile(
            value: ThemeController.followSystem,
            onChanged: (v) async {
              ThemeController.setFollowSystem(v, currentDark: dark);
              await LocalStore.setFollowSystem(v);
              if (!v) await LocalStore.setDarkMode(dark);
              if (mounted) setState(() {});
            },
            title: Text('跟随系统深浅模式', style: TextStyle(fontSize: 14.sp)),
            subtitle: Text(
              ThemeController.followSystem ? '按手机设置自动切换' : '当前使用手动设置',
              style: TextStyle(fontSize: 11.5.sp, color: sub),
            ),
            secondary: const Icon(Icons.brightness_auto_outlined),
            contentPadding: EdgeInsets.symmetric(horizontal: 12.w),
          ),
          SwitchListTile(
            value: dark,
            onChanged: ThemeController.followSystem
                ? null
                : (v) async {
                    ThemeController.setDark(v);
                    await LocalStore.setDarkMode(v);
                    await LocalStore.setFollowSystem(false);
                    if (mounted) setState(() {});
                  },
            title: Text('深色模式', style: TextStyle(fontSize: 14.sp)),
            subtitle: ThemeController.followSystem
                ? Text('已跟随系统，先关掉上面那项才能手动切换',
                    style: TextStyle(fontSize: 11.5.sp, color: sub))
                : null,
            secondary: const Icon(Icons.dark_mode_outlined),
            contentPadding: EdgeInsets.symmetric(horizontal: 12.w),
          ),
          ListTile(
            contentPadding: EdgeInsets.symmetric(horizontal: 12.w),
            // 【在线发音】口音 + 在线/系统 TTS 切换、缓存清理
            leading: const Icon(Icons.volume_up_outlined),
            title: Text('发音设置', style: TextStyle(fontSize: 14.sp)),
            subtitle: Text(
              '${LocalStore.audioAccent == 1 ? '英音' : '美音'} · '
              '${LocalStore.audioOnline ? '在线真人发音' : '系统 TTS'}',
              style: TextStyle(fontSize: 11.5.sp, color: sub),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: _openAudioSettings,
          ),
          ListTile(
            contentPadding: EdgeInsets.symmetric(horizontal: 12.w),
            leading: const Icon(Icons.sync),
            title: Text('同步学习记录', style: TextStyle(fontSize: 14.sp)),
            subtitle: Text(_pending > 0 ? '有 $_pending 条记录待同步' : '所有记录已同步',
                style: TextStyle(fontSize: 11.5.sp, color: sub)),
            trailing: _syncing
                ? SizedBox(width: 18.w, height: 18.w, child: const CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.chevron_right),
            onTap: _syncing ? null : _sync,
          ),
        ]),
        SizedBox(height: 14.h),
        _group([
          ListTile(
            contentPadding: EdgeInsets.symmetric(horizontal: 12.w),
            leading: const Icon(Icons.backup_outlined),
            title: Text('导出词本备份', style: TextStyle(fontSize: 14.sp)),
            subtitle: Text('导出为 csv 文件，可随时重新导入', style: TextStyle(fontSize: 11.5.sp, color: sub)),
            trailing: const Icon(Icons.chevron_right),
            onTap: _exportBackup,
          ),
          ListTile(
            contentPadding: EdgeInsets.symmetric(horizontal: 12.w),
            leading: const Icon(Icons.password_outlined),
            title: Text('修改密码', style: TextStyle(fontSize: 14.sp)),
            trailing: const Icon(Icons.chevron_right),
            onTap: _changePassword,
          ),
          // 【App 版本更新】手动检查入口（启动时也会自动查一次）
          ListTile(
            contentPadding: EdgeInsets.symmetric(horizontal: 12.w),
            leading: const Icon(Icons.system_update_alt_rounded),
            title: Text('检查更新', style: TextStyle(fontSize: 14.sp)),
            subtitle: Text(
              _checkingUpdate ? '正在检查…' : '当前 build $_appCode',
              style: TextStyle(fontSize: 11.5.sp, color: sub),
            ),
            trailing: _checkingUpdate
                ? SizedBox(
                    width: 18.w,
                    height: 18.w,
                    child: const CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.chevron_right),
            onTap: _checkingUpdate ? null : _checkUpdate,
          ),
          ListTile(
            contentPadding: EdgeInsets.symmetric(horizontal: 12.w),
            leading: const Icon(Icons.restart_alt, color: AppColors.danger),
            title: Text('重置全部学习记录', style: TextStyle(fontSize: 14.sp, color: AppColors.danger)),
            onTap: _resetAll,
          ),
        ]),
        SizedBox(height: 14.h),
        _group([
          ListTile(
            contentPadding: EdgeInsets.symmetric(horizontal: 12.w),
            leading: const Icon(Icons.privacy_tip_outlined),
            title: Text('隐私政策', style: TextStyle(fontSize: 14.sp)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _openDoc('隐私政策', LegalText.privacy),
          ),
          ListTile(
            contentPadding: EdgeInsets.symmetric(horizontal: 12.w),
            leading: const Icon(Icons.description_outlined),
            title: Text('用户协议', style: TextStyle(fontSize: 14.sp)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _openDoc('用户协议', LegalText.agreement),
          ),
        ]),
        SizedBox(height: 14.h),
        _group([
          ListTile(
            contentPadding: EdgeInsets.symmetric(horizontal: 12.w),
            leading: const Icon(Icons.logout, color: AppColors.danger),
            title: Text('退出登录', style: TextStyle(fontSize: 14.sp, color: AppColors.danger)),
            onTap: _logout,
          ),
          ListTile(
            contentPadding: EdgeInsets.symmetric(horizontal: 12.w),
            leading: const Icon(Icons.person_remove_outlined, color: AppColors.danger),
            title: Text('注销账号', style: TextStyle(fontSize: 14.sp, color: AppColors.danger)),
            subtitle: Text('永久删除账号与全部学习数据',
                style: TextStyle(fontSize: 11.5.sp, color: sub)),
            onTap: _deleteAccount,
          ),
        ]),
        SizedBox(height: 18.h),
        Center(
          child: Text('艾宾浩斯记忆曲线 · 1/2/4/7/15/30 天',
              style: TextStyle(fontSize: 11.sp, color: sub)),
        ),
      ],
    );
  }

  /// 【在线发音】发音设置面板：口音选择、在线真人发音开关、缓存清理
  Future<void> _openAudioSettings() async {
    var cacheBytes = await AudioService.cacheSize();
    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final accent = LocalStore.audioAccent;
          final online = LocalStore.audioOnline;
          return SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: EdgeInsets.only(bottom: 6.h),
                  child: Text('发音设置',
                      style: TextStyle(fontSize: 15.sp, fontWeight: FontWeight.w600)),
                ),
                ListTile(
                  leading: const Icon(Icons.record_voice_over_outlined),
                  title: const Text('美音'),
                  subtitle: const Text('美式发音，考研词库默认'),
                  trailing: accent == 2
                      ? const Icon(Icons.check_circle, color: AppColors.primary)
                      : null,
                  onTap: () async {
                    await LocalStore.setAudioAccent(2);
                    setSheet(() {});
                    setState(() {});
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.record_voice_over_outlined),
                  title: const Text('英音'),
                  subtitle: const Text('英式发音'),
                  trailing: accent == 1
                      ? const Icon(Icons.check_circle, color: AppColors.primary)
                      : null,
                  onTap: () async {
                    await LocalStore.setAudioAccent(1);
                    setSheet(() {});
                    setState(() {});
                  },
                ),
                const Divider(height: 1),
                SwitchListTile(
                  value: online,
                  title: const Text('在线真人发音'),
                  subtitle: const Text('关闭后使用手机系统 TTS 朗读'),
                  onChanged: (v) async {
                    await LocalStore.setAudioOnline(v);
                    setSheet(() {});
                    setState(() {});
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.cleaning_services_outlined),
                  title: const Text('清除发音缓存'),
                  subtitle: Text('已缓存 ${AudioService.formatSize(cacheBytes)}'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () async {
                    await AudioService.clearCache();
                    final size = await AudioService.cacheSize();
                    setSheet(() => cacheBytes = size);
                    if (ctx.mounted) {
                      ScaffoldMessenger.of(ctx)
                          .showSnackBar(const SnackBar(content: Text('发音缓存已清除')));
                    }
                  },
                ),
                SizedBox(height: 8.h),
              ],
            ),
          );
        },
      ),
    );
    if (mounted) setState(() {});
  }

  Widget _group(List<Widget> children) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16.r),
      ),
      child: Column(children: children),
    );
  }
}
