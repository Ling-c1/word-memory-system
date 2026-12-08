import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../core/api_client.dart';
import '../core/app_theme.dart';
import '../db/local_store.dart';
import '../models/word_book.dart';
import '../services/app_update_service.dart';
import '../services/notebook_service.dart';
import '../services/study_service.dart';
import '../widgets/glass_bottom_nav.dart';
import '../widgets/update_dialog.dart';
import 'book_detail_page.dart';
import 'home_dashboard.dart';
import 'import_page.dart';
import 'notebook_page.dart';
import 'profile_page.dart';
import 'stats_page.dart';

/// 主页面：首页 / 生词本 / 词库 / 统计 / 我的 五个 Tab
/// 职责拆分：首页只放「今天该干什么」（Learn / Review + 今日进度），
/// 词本管理（官方词库、我的词本、导入）统一交给「词库」Tab。
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _index = 0;
  final _homeKey = GlobalKey<HomeDashboardState>();
  final _booksKey = GlobalKey<BookshelfViewState>();
  final _notebookKey = GlobalKey<NotebookPageState>();

  /// 【毛玻璃底部导航】生词本角标数字
  int _notebookCount = 0;

  @override
  void initState() {
    super.initState();
    _notebookCount = NotebookService.count;
    // 【App 版本更新】启动时查一次：比 versionCode → 有新版弹窗 → 下载 → 拉起安装器
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkUpdateOnLaunch());
  }

  /// 切换 Tab：顺手刷新目标页，保证数字与角标是最新的
  void _switchTab(int i) {
    setState(() => _index = i);
    switch (i) {
      case 0:
        _homeKey.currentState?.refresh();
      case 1:
        // 进入生词本时拉一次服务端数据（换设备恢复 + 补传离线操作）
        _notebookKey.currentState?.refresh().then((_) {
          if (mounted) setState(() => _notebookCount = NotebookService.count);
        });
      case 2:
        _booksKey.currentState?.reload();
    }
  }

  /// 生词本数量变化后（收藏 / 移出）同步角标
  void _syncNotebookBadge() {
    if (!mounted) return;
    final n = NotebookService.count;
    if (n != _notebookCount) setState(() => _notebookCount = n);
  }

  /// 启动时的静默检查：网络失败 / 无更新都不打扰用户
  Future<void> _checkUpdateOnLaunch() async {
    await AppUpdateService.checkOnLaunch();
    final info = AppUpdateService.pending.value;
    if (info == null || !mounted) return;
    AppUpdateService.consume();
    final code = await AppUpdateService.installedVersionCode();
    if (!mounted) return;
    await showUpdateDialog(context, info, currentCode: code);
  }

  @override
  Widget build(BuildContext context) {
    const titles = ['Word Memory', '生词本', '词库', '学习统计', '我的'];
    return Scaffold(
      // 让 body 延伸到导航栏下面，毛玻璃才能真实模糊到背后滚动的内容
      extendBody: true,
      appBar: AppBar(
        title: Text(titles[_index], style: TextStyle(fontSize: 17.sp, fontWeight: FontWeight.w600)),
        actions: [
          // 同步入口放在「词库」Tab（首页已有下拉刷新）
          if (_index == 2)
            IconButton(
              tooltip: '同步数据',
              icon: const Icon(Icons.sync),
              onPressed: () async {
                try {
                  await SyncService.pushPending();
                  await SyncService.pullAll();
                  await _booksKey.currentState?.reload();
                  _syncNotebookBadge();
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('已与服务器同步')),
                  );
                } on ApiException catch (e) {
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
                }
              },
            ),
        ],
      ),
      body: IndexedStack(
        index: _index,
        children: [
          HomeDashboardView(key: _homeKey, onChanged: _syncNotebookBadge),
          // 【生词本模块】独立页面 + 底部导航入口（带数字角标）
          NotebookPage(key: _notebookKey),
          BookshelfView(key: _booksKey),
          const StatsPage(),
          const ProfilePage(),
        ],
      ),
      floatingActionButton: _index == 2
          ? FloatingActionButton.extended(
              onPressed: () async {
                final imported = await Navigator.of(context).push<bool>(
                  MaterialPageRoute(builder: (_) => const ImportPage()),
                );
                if (imported == true) {
                  await _booksKey.currentState?.reload();
                }
              },
              icon: const Icon(Icons.add),
              label: const Text('导入词本'),
            )
          : null,
      // 【毛玻璃底部导航】悬浮 + 深玻璃 + 大圆角，选中蓝色高亮
      bottomNavigationBar: GlassBottomNav(
        currentIndex: _index,
        onTap: _switchTab,
        items: [
          const GlassNavItem(
            icon: Icons.home_outlined,
            activeIcon: Icons.home_rounded,
            label: '首页',
          ),
          GlassNavItem(
            icon: Icons.star_border_rounded,
            activeIcon: Icons.star_rounded,
            label: '生词本',
            badge: _notebookCount,
          ),
          const GlassNavItem(
            icon: Icons.menu_book_outlined,
            activeIcon: Icons.menu_book_rounded,
            label: '词库',
          ),
          const GlassNavItem(
            icon: Icons.insights_outlined,
            activeIcon: Icons.insights_rounded,
            label: '统计',
          ),
          const GlassNavItem(
            icon: Icons.person_outline_rounded,
            activeIcon: Icons.person_rounded,
            label: '我的',
          ),
        ],
      ),
    );
  }
}

/// 词本书架
class BookshelfView extends StatefulWidget {
  const BookshelfView({super.key});

  @override
  State<BookshelfView> createState() => BookshelfViewState();
}

class BookshelfViewState extends State<BookshelfView> {
  List<WordBook> _books = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    reload();
  }

  Future<void> reload() async {
    setState(() => _loading = true);
    // 先展示本地缓存，联网后再刷新（离线可用）
    setState(() => _books = LocalStore.books());
    try {
      await SyncService.pullAll();
      if (mounted) setState(() => _books = LocalStore.books());
    } on ApiException {
      // 离线：保持本地数据
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading && _books.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_books.isEmpty) {
      return RefreshIndicator(
        onRefresh: reload,
        child: ListView(
          padding: EdgeInsets.fromLTRB(18.w, 10.h, 18.w, 110.h),
          children: [
            SizedBox(height: 40.h),
            _emptyView(),
          ],
        ),
      );
    }
    final official = _books.where((b) => b.isOfficial).toList();
    final custom = _books.where((b) => !b.isOfficial).toList();

    return RefreshIndicator(
      onRefresh: reload,
      child: ListView(
        padding: EdgeInsets.fromLTRB(18.w, 10.h, 18.w, 110.h),
        children: [
          _sectionHeader('官方词库', '${official.length} 本'),
          ...official.map(_bookCard),
          SizedBox(height: 18.h),
          _sectionHeader('我的词本', '${custom.length} 本'),
          if (custom.isEmpty)
            Padding(
              padding: EdgeInsets.symmetric(vertical: 26.h),
              child: Center(
                child: Text('还没有自定义词本，点右下角导入 txt / csv',
                    style: TextStyle(fontSize: 13.sp, color: AppTheme.subText(context))),
              ),
            ),
          ...custom.map(_bookCard),
        ],
      ),
    );
  }

  Widget _emptyView() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.auto_stories_outlined, size: 56.w, color: AppTheme.subText(context)),
          SizedBox(height: 12.h),
          Text('还没有词本，先导入一份吧', style: TextStyle(fontSize: 14.sp)),
        ],
      ),
    );
  }

  Widget _sectionHeader(String title, String count) {
    return Padding(
      padding: EdgeInsets.only(bottom: 10.h, top: 6.h),
      child: Row(
        children: [
          Text(title, style: TextStyle(fontSize: 15.sp, fontWeight: FontWeight.w600)),
          SizedBox(width: 8.w),
          Text(count, style: TextStyle(fontSize: 12.sp, color: AppTheme.subText(context))),
        ],
      ),
    );
  }

  Widget _bookCard(WordBook book) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: EdgeInsets.only(bottom: 12.h),
      child: GestureDetector(
        onTap: () async {
          await Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => BookDetailPage(bookId: book.id)),
          );
          reload();
        },
        onLongPress: () => _showBookActions(book),
        child: Container(
          padding: EdgeInsets.all(16.w),
          decoration: BoxDecoration(
            color: dark ? AppColors.darkCard : Colors.white,
            borderRadius: BorderRadius.circular(18.r),
            boxShadow: dark ? null : [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 14, offset: const Offset(0, 4))],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 42.w,
                    height: 42.w,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: book.isOfficial
                            ? [AppColors.primary, AppColors.primaryDark]
                            : [AppColors.success, const Color(0xFF7BD3C8)],
                      ),
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                    child: Icon(book.isOfficial ? Icons.workspace_premium : Icons.folder_open,
                        color: Colors.white, size: 21.w),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(book.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 15.sp, fontWeight: FontWeight.w600)),
                        SizedBox(height: 4.h),
                        Text('${book.wordCount} 词 · 已学 ${book.learnedCount}',
                            style: TextStyle(fontSize: 12.sp, color: AppTheme.subText(context))),
                      ],
                    ),
                  ),
                  if (book.dueCount > 0)
                    Container(
                      padding: EdgeInsets.symmetric(horizontal: 9.w, vertical: 4.h),
                      decoration: BoxDecoration(
                        color: AppColors.danger.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(20.r),
                      ),
                      child: Text('待复习 ${book.dueCount}',
                          style: TextStyle(fontSize: 11.sp, color: AppColors.danger)),
                    ),
                ],
              ),
              SizedBox(height: 14.h),
              ClipRRect(
                borderRadius: BorderRadius.circular(6.r),
                child: LinearProgressIndicator(
                  value: book.progress,
                  minHeight: 6.h,
                  backgroundColor: (dark ? Colors.white : Colors.black).withOpacity(0.06),
                  valueColor: const AlwaysStoppedAnimation(AppColors.primary),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showBookActions(WordBook book) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('重命名词本'),
              onTap: () {
                Navigator.pop(ctx);
                _rename(book);
              },
            ),
            ListTile(
              leading: const Icon(Icons.restart_alt),
              title: const Text('重置本词本学习记录'),
              onTap: () async {
                Navigator.pop(ctx);
                await StudyService.resetBook(book.id);
                reload();
              },
            ),
            if (!book.isOfficial)
              ListTile(
                leading: const Icon(Icons.delete_outline, color: AppColors.danger),
                title: const Text('删除词本', style: TextStyle(color: AppColors.danger)),
                onTap: () async {
                  Navigator.pop(ctx);
                  await _delete(book);
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _rename(WordBook book) async {
    final ctrl = TextEditingController(text: book.name);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('重命名词本'),
        content: TextField(controller: ctrl, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          TextButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: const Text('确定')),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;
    try {
      await Api.put('/word-books/${book.id}', data: {'name': name});
      await LocalStore.saveBook(book.copyWith(name: name));
      reload();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _delete(WordBook book) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除词本'),
        content: Text('删除「${book.name}」后，该词本的学习记录也会一起清除，确定吗？'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('删除', style: TextStyle(color: AppColors.danger)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await Api.delete('/word-books/${book.id}');
      await LocalStore.deleteBook(book.id);
      reload();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }
}
