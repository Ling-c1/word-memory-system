import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:word_memory_app/core/app_theme.dart';
import 'package:word_memory_app/services/app_update_service.dart';
import 'package:word_memory_app/widgets/update_dialog.dart';

/// 【App 版本更新】解析与弹窗的基础校验。
/// 真实下载/安装依赖 Android 原生通道，只能在真机验证。
void main() {
  group('UpdateInfo 解析', () {
    test('hasUpdate=false 时不返回更新信息', () {
      expect(UpdateInfo.fromJson({'hasUpdate': false, 'versionCode': 9}), isNull);
    });

    test('缺少下载地址时视为无更新', () {
      expect(
        UpdateInfo.fromJson({'hasUpdate': true, 'versionCode': 9, 'downloadUrl': ''}),
        isNull,
      );
    });

    test('字段完整时正常解析', () {
      final info = UpdateInfo.fromJson({
        'hasUpdate': true,
        'versionCode': 4,
        'versionName': '1.3.0',
        'downloadUrl': 'http://47.97.245.193/download/a.apk',
        'fileSize': 17091788,
        'changelog': '1. 新增更新提示\n2. 修复若干问题\n',
        'forceUpdate': true,
      })!;
      expect(info.versionCode, 4);
      expect(info.versionName, '1.3.0');
      expect(info.forceUpdate, isTrue);
      // 空行被过滤，两行日志
      expect(info.changelogLines.length, 2);
      expect(info.changelogLines.first, '1. 新增更新提示');
      expect(info.sizeText, '16.3 MB');
    });

    test('大小格式化', () {
      expect(AppUpdateService.formatSize(0), '未知大小');
      expect(AppUpdateService.formatSize(900), '900 B');
      expect(AppUpdateService.formatSize(2048), '2 KB');
      expect(AppUpdateService.formatSize(5 * 1024 * 1024), '5.0 MB');
    });
  });

  const info = UpdateInfo(
    versionCode: 4,
    versionName: '1.3.0',
    downloadUrl: 'http://47.97.245.193/download/a.apk',
    fileSize: 17091788,
    changelog: '1. 新增更新提示\n2. 修复若干问题',
    forceUpdate: false,
  );

  Future<void> pump(WidgetTester t, UpdateInfo data) async {
    t.view.physicalSize = const Size(1170, 2532);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(ScreenUtilInit(
      designSize: const Size(390, 844),
      builder: (_, __) => MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(body: Center(child: UpdateDialog(info: data, currentCode: 3))),
      ),
    ));
    await t.pumpAndSettle();
  }

  testWidgets('弹窗展示版本号、包大小与更新日志，可跳过', (t) async {
    await pump(t, info);
    expect(find.text('发现新版本'), findsOneWidget);
    expect(find.text('v1.3.0'), findsOneWidget);
    expect(find.text('16.3 MB'), findsOneWidget);
    expect(find.text('1. 新增更新提示'), findsOneWidget);
    expect(find.text('2. 修复若干问题'), findsOneWidget);
    expect(find.text('以后再说'), findsOneWidget);
    expect(find.text('立即更新'), findsOneWidget);
  });

  testWidgets('强制更新时没有「以后再说」，并标记必须更新', (t) async {
    await pump(t, const UpdateInfo(
      versionCode: 4,
      versionName: '1.3.0',
      downloadUrl: 'http://47.97.245.193/download/a.apk',
      fileSize: 17091788,
      changelog: '1. 接口不兼容，必须升级',
      forceUpdate: true,
    ));
    expect(find.text('以后再说'), findsNothing);
    expect(find.text('必须更新'), findsOneWidget);
    expect(find.text('立即更新'), findsOneWidget);
  });

  testWidgets('过长的更新日志不会撑破弹窗', (t) async {
    final long = List.generate(30, (i) => '第 ${i + 1} 条更新内容，用来验证滚动区域高度受限')
        .join('\n');
    await pump(t, UpdateInfo(
      versionCode: 9,
      versionName: '2.0.0',
      downloadUrl: 'http://47.97.245.193/download/a.apk',
      fileSize: 20000000,
      changelog: long,
      forceUpdate: false,
    ));
    expect(t.takeException(), isNull);
    expect(find.byType(SingleChildScrollView), findsWidgets);
  });
}
