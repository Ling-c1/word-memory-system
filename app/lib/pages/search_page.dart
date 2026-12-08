import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../core/api_client.dart';
import '../core/app_theme.dart';
import '../db/local_store.dart';
import '../models/word.dart';
import '../services/study_service.dart';
import '../services/audio_service.dart';
import '../services/tts_service.dart';

/// 全局单词搜索：可查看详情、手动加入复习队列
class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final _ctrl = TextEditingController();
  List<Word> _result = [];
  bool _loading = false;
  String _tip = '';

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _search(String keyword) async {
    if (keyword.trim().isEmpty) return;
    setState(() {
      _loading = true;
      _tip = '';
    });
    try {
      final data = await Api.get('/study/search', query: {'keyword': keyword.trim()});
      final list = (data as List)
          .map((e) => Word.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      setState(() {
        _result = list;
        _tip = list.isEmpty ? '没有找到相关单词' : '';
      });
    } on ApiException catch (e) {
      setState(() => _tip = '搜索失败：${e.message}');
    } finally {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sub = AppTheme.subText(context);
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _ctrl,
          autofocus: true,
          textInputAction: TextInputAction.search,
          style: TextStyle(fontSize: 15.sp),
          decoration: InputDecoration(
            hintText: '搜索所有词本的单词',
            border: InputBorder.none,
            suffixIcon: IconButton(
              icon: const Icon(Icons.search),
              onPressed: () => _search(_ctrl.text),
            ),
          ),
          onSubmitted: _search,
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView.separated(
              padding: EdgeInsets.symmetric(horizontal: 18.w, vertical: 10.h),
              itemCount: _result.length + (_tip.isEmpty ? 0 : 1),
              separatorBuilder: (_, __) => Divider(height: 1, color: sub.withOpacity(0.12)),
              itemBuilder: (context, i) {
                if (_tip.isNotEmpty) {
                  return Padding(
                    padding: EdgeInsets.symmetric(vertical: 30.h),
                    child: Center(child: Text(_tip, style: TextStyle(fontSize: 13.sp, color: sub))),
                  );
                }
                final w = _result[i];
                final record = LocalStore.record(w.id);
                return ListTile(
                  contentPadding: EdgeInsets.symmetric(vertical: 4.h),
                  title: Row(
                    children: [
                      Text(w.word, style: TextStyle(fontSize: 15.sp, fontWeight: FontWeight.w600)),
                      SizedBox(width: 8.w),
                      Text(w.phonetic, style: TextStyle(fontSize: 11.5.sp, color: sub)),
                    ],
                  ),
                  subtitle: Text(w.meaning,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12.sp, color: sub)),
                  trailing: IconButton(
                    icon: const Icon(Icons.add_circle_outline, size: 21),
                    onPressed: () async {
                      await StudyService.addToReviewQueue(w.bookId, w.id);
                      if (!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('${w.word} 已加入今日复习队列')),
                      );
                    },
                  ),
                  onTap: () {
                    showModalBottomSheet(
                      context: context,
                      showDragHandle: true,
                      builder: (ctx) => Padding(
                        padding: EdgeInsets.fromLTRB(22.w, 0, 22.w, 26.h),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(w.word,
                                      style: TextStyle(fontSize: 22.sp, fontWeight: FontWeight.w700)),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.volume_up),
                                  onPressed: () => AudioService.playWord(w.word),
                                ),
                              ],
                            ),
                            Text(w.phonetic, style: TextStyle(fontSize: 12.sp, color: sub)),
                            SizedBox(height: 10.h),
                            Text(w.meaning, style: TextStyle(fontSize: 14.sp)),
                            if (w.sentence.isNotEmpty) ...[
                              SizedBox(height: 10.h),
                              Text(w.sentence, style: TextStyle(fontSize: 12.5.sp, height: 1.5)),
                              Text(w.sentenceCn,
                                  style: TextStyle(fontSize: 12.sp, color: sub, height: 1.5)),
                            ],
                            SizedBox(height: 12.h),
                            Text(
                              record == null
                                  ? '状态：未学习'
                                  : '阶段 ${record.stage} · 复习 ${record.reviewCount} 次 · 下次 ${record.nextReviewDate}',
                              style: TextStyle(fontSize: 11.5.sp, color: sub),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
    );
  }
}
