import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../core/api_client.dart';
import '../core/app_theme.dart';
import '../db/local_store.dart';
import '../services/import_service.dart';
import '../services/study_service.dart';

/// 导入词本：选择本地 txt / csv → 预览 → 上传生成自定义词本
class ImportPage extends StatefulWidget {
  const ImportPage({super.key});

  @override
  State<ImportPage> createState() => _ImportPageState();
}

class _ImportPageState extends State<ImportPage> {
  final _nameCtrl = TextEditingController();
  PickedFile? _file;
  List<ImportRow> _rows = [];
  bool _uploading = false;
  int? _targetBookId; // null 表示新建词本

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  int get _okCount => _rows.where((e) => e.isOk).length;

  int get _errorCount => _rows.length - _okCount;

  Future<void> _pick() async {
    final file = await ImportService.pick();
    if (file == null) return;
    final rows = ImportService.parse(file.bytes);
    setState(() {
      _file = file;
      _rows = rows;
      if (_nameCtrl.text.isEmpty) {
        _nameCtrl.text = file.name.replaceAll(RegExp(r'\.(csv|txt)$'), '');
      }
    });
  }

  Future<void> _upload() async {
    final file = _file;
    if (file == null) {
      _toast('请先选择文件');
      return;
    }
    if (_okCount == 0) {
      _toast('没有可导入的单词，请检查文件格式');
      return;
    }
    setState(() => _uploading = true);
    try {
      final res = await ImportService.upload(
        file,
        name: _nameCtrl.text,
        bookId: _targetBookId,
      );
      await SyncService.pullAll();
      if (!mounted) return;
      _toast('导入成功，新增 ${res['successCount']} 个单词');
      Navigator.pop(context, true);
    } on ApiException catch (e) {
      _toast('导入失败：${e.message}');
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final sub = AppTheme.subText(context);
    final customBooks = LocalStore.books().where((b) => !b.isOfficial).toList();

    return Scaffold(
      appBar: AppBar(title: Text('导入词本', style: TextStyle(fontSize: 17.sp))),
      body: ListView(
        padding: EdgeInsets.fromLTRB(18.w, 8.h, 18.w, 120.h),
        children: [
          _formatCard(sub),
          SizedBox(height: 14.h),
          SizedBox(
            height: 52.h,
            child: OutlinedButton.icon(
              onPressed: _pick,
              icon: const Icon(Icons.folder_open, size: 20),
              label: Text(_file == null ? '选择 txt / csv 文件' : '重新选择文件'),
              style: OutlinedButton.styleFrom(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
              ),
            ),
          ),
          if (_file != null) ...[
            SizedBox(height: 12.h),
            Text('已选择：${_file!.name}', style: TextStyle(fontSize: 12.sp, color: sub)),
            SizedBox(height: 14.h),
            _summary(sub),
            SizedBox(height: 14.h),
            _previewList(sub),
            SizedBox(height: 16.h),
            Container(
              padding: EdgeInsets.all(14.w),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(16.r),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('导入到', style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.w600)),
                  SizedBox(height: 10.h),
                  DropdownButtonFormField<int?>(
                    value: _targetBookId,
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: Theme.of(context).scaffoldBackgroundColor,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12.r),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 4.h),
                    ),
                    items: [
                      const DropdownMenuItem<int?>(value: null, child: Text('新建词本')),
                      ...customBooks.map((b) => DropdownMenuItem<int?>(
                            value: b.id,
                            child: Text('追加到：${b.name}', overflow: TextOverflow.ellipsis),
                          )),
                    ],
                    onChanged: (v) => setState(() => _targetBookId = v),
                  ),
                  if (_targetBookId == null) ...[
                    SizedBox(height: 12.h),
                    TextField(
                      controller: _nameCtrl,
                      decoration: InputDecoration(
                        labelText: '词本名称',
                        filled: true,
                        fillColor: Theme.of(context).scaffoldBackgroundColor,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12.r),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(18.w, 8.h, 18.w, 12.h),
          child: SizedBox(
            height: 52.h,
            child: ElevatedButton(
              onPressed: _uploading ? null : _upload,
              child: _uploading
                  ? SizedBox(
                      width: 20.w,
                      height: 20.w,
                      child: const CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : Text('确认导入（$_okCount 个）', style: TextStyle(fontSize: 15.sp)),
            ),
          ),
        ),
      ),
    );
  }

  Widget _formatCard(Color sub) {
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: AppColors.primary.withOpacity(0.07),
        borderRadius: BorderRadius.circular(16.r),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.info_outline, size: 18, color: AppColors.primary),
              SizedBox(width: 8.w),
              Text('文件格式说明', style: TextStyle(fontSize: 13.5.sp, fontWeight: FontWeight.w600)),
            ],
          ),
          SizedBox(height: 10.h),
          Text(
            '字段顺序：单词,音标,中文释义,例句,例句翻译,图片url\n'
            '· 首行写表头会自动跳过\n'
            '· 图片 url 可留空，卡片会自动隐藏图片区\n'
            '· 解析失败的行会提示并跳过，不影响其它单词',
            style: TextStyle(fontSize: 12.sp, height: 1.7, color: sub),
          ),
        ],
      ),
    );
  }

  Widget _summary(Color sub) {
    return Row(
      children: [
        _chip('共 ${_rows.length} 行', AppColors.primary),
        SizedBox(width: 8.w),
        _chip('可导入 $_okCount', AppColors.success),
        SizedBox(width: 8.w),
        if (_errorCount > 0) _chip('异常 $_errorCount', AppColors.danger),
      ],
    );
  }

  Widget _chip(String text, Color color) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20.r),
      ),
      child: Text(text, style: TextStyle(fontSize: 11.5.sp, color: color)),
    );
  }

  Widget _previewList(Color sub) {
    final preview = _rows.take(30).toList();
    return Container(
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16.r),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('导入预览（前 ${preview.length} 条）',
              style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.w600)),
          SizedBox(height: 8.h),
          ...preview.map((r) => Padding(
                padding: EdgeInsets.symmetric(vertical: 5.h),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 26.w,
                      child: Text('${r.line}', style: TextStyle(fontSize: 11.sp, color: sub)),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(r.isOk ? r.word : r.word,
                              style: TextStyle(
                                fontSize: 13.sp,
                                fontWeight: FontWeight.w500,
                                color: r.isOk ? null : AppColors.danger,
                                decoration: r.isOk ? null : TextDecoration.lineThrough,
                              )),
                          if (r.isOk && r.meaning.isNotEmpty)
                            Text(r.meaning,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 11.5.sp, color: sub)),
                          if (!r.isOk)
                            Text(r.error!,
                                style: TextStyle(fontSize: 11.sp, color: AppColors.danger)),
                        ],
                      ),
                    ),
                  ],
                ),
              )),
        ],
      ),
    );
  }
}
