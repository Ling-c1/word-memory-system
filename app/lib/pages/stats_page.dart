import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart';

import '../core/app_theme.dart';
import '../db/local_store.dart';
import '../models/study_record.dart';
import '../models/word.dart';
import '../services/study_service.dart';
import '../services/audio_service.dart';
import '../services/tts_service.dart';
import 'search_page.dart';

/// 学习统计：今日看板 + 打卡日历 + 薄弱单词本
class StatsPage extends StatefulWidget {
  const StatsPage({super.key});

  @override
  State<StatsPage> createState() => _StatsPageState();
}

class _StatsPageState extends State<StatsPage> {
  TodayStats _stats = const TodayStats(
    newWordDone: 0,
    reviewDone: 0,
    dueCount: 0,
    reviewTimes: 0,
    studyDays: 0,
    streakDays: 0,
    totalWords: 0,
    masteredCount: 0,
  );
  List<Word> _weak = [];
  List<DailyLog> _logs = [];
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    setState(() {
      _stats = StudyService.todayStats();
      _weak = StudyService.weakWords();
      _logs = LocalStore.allDailyLogs();
    });
  }

  @override
  Widget build(BuildContext context) {
    final sub = AppTheme.subText(context);
    return RefreshIndicator(
      onRefresh: () async => _load(),
      child: ListView(
        padding: EdgeInsets.fromLTRB(18.w, 8.h, 18.w, 118.h),
        children: [
          _todayBoard(sub),
          SizedBox(height: 16.h),
          _calendarCard(sub),
          SizedBox(height: 16.h),
          _weakCard(sub),
        ],
      ),
    );
  }

  Widget _todayBoard(Color sub) {
    return Container(
      padding: EdgeInsets.all(18.w),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primary, AppColors.primaryDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20.r),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('今日学习', style: TextStyle(fontSize: 14.sp, color: Colors.white.withOpacity(0.9))),
          SizedBox(height: 14.h),
          Row(
            children: [
              _metric('新词', _stats.newWordDone),
              _metric('复习', _stats.reviewDone),
              _metric('待复习', _stats.dueCount),
              _metric('记忆次数', _stats.reviewTimes),
            ],
          ),
          SizedBox(height: 16.h),
          Row(
            children: [
              _smallPill(Icons.local_fire_department, '连续 ${_stats.streakDays} 天'),
              SizedBox(width: 8.w),
              _smallPill(Icons.calendar_month, '累计 ${_stats.studyDays} 天'),
              SizedBox(width: 8.w),
              _smallPill(Icons.check_circle, '掌握 ${_stats.masteredCount}'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _metric(String label, int value) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$value', style: TextStyle(fontSize: 24.sp, color: Colors.white, fontWeight: FontWeight.w700)),
          SizedBox(height: 2.h),
          Text(label, style: TextStyle(fontSize: 11.sp, color: Colors.white.withOpacity(0.8))),
        ],
      ),
    );
  }

  Widget _smallPill(IconData icon, String text) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 9.w, vertical: 5.h),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.18),
        borderRadius: BorderRadius.circular(20.r),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: Colors.white),
          SizedBox(width: 4.w),
          Text(text, style: TextStyle(fontSize: 10.5.sp, color: Colors.white)),
        ],
      ),
    );
  }

  /// 打卡日历
  Widget _calendarCard(Color sub) {
    final firstDay = DateTime(_month.year, _month.month, 1);
    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    final startWeekday = firstDay.weekday % 7; // 周日为 0
    final studied = _logs.map((e) => e.date).toSet();

    return Container(
      padding: EdgeInsets.fromLTRB(16.w, 14.w, 16.w, 16.w),
      decoration: BoxDecoration(
        color: Theme.of(context).brightness == Brightness.dark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(18.r),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Text('打卡日历', style: TextStyle(fontSize: 15.sp, fontWeight: FontWeight.w600)),
              const Spacer(),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.chevron_left, size: 20),
                onPressed: () => setState(() => _month = DateTime(_month.year, _month.month - 1)),
              ),
              Text(DateFormat('yyyy/MM').format(_month), style: TextStyle(fontSize: 13.sp)),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.chevron_right, size: 20),
                onPressed: () => setState(() => _month = DateTime(_month.year, _month.month + 1)),
              ),
            ],
          ),
          SizedBox(height: 6.h),
          Row(
            children: ['日', '一', '二', '三', '四', '五', '六']
                .map((w) => Expanded(
                      child: Center(
                        child: Text(w, style: TextStyle(fontSize: 11.sp, color: sub)),
                      ),
                    ))
                .toList(),
          ),
          SizedBox(height: 6.h),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: startWeekday + daysInMonth,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
            ),
            itemBuilder: (context, index) {
              if (index < startWeekday) return const SizedBox.shrink();
              final day = index - startWeekday + 1;
              final date = '${_month.year.toString().padLeft(4, '0')}-'
                  '${_month.month.toString().padLeft(2, '0')}-'
                  '${day.toString().padLeft(2, '0')}';
              final active = studied.contains(date);
              final isToday = date == LocalStore.todayStr;
              return Container(
                decoration: BoxDecoration(
                  color: active ? AppColors.primary.withOpacity(0.12) : Colors.transparent,
                  borderRadius: BorderRadius.circular(9.r),
                  border: isToday
                      ? Border.all(color: AppColors.primary, width: 1.2)
                      : null,
                ),
                child: Center(
                  child: Text(
                    '$day',
                    style: TextStyle(
                      fontSize: 11.5.sp,
                      color: active ? AppColors.primary : sub,
                      fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  /// 薄弱单词本
  Widget _weakCard(Color sub) {
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Theme.of(context).brightness == Brightness.dark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(18.r),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('薄弱单词本', style: TextStyle(fontSize: 15.sp, fontWeight: FontWeight.w600)),
              SizedBox(width: 8.w),
              Text('${_weak.length} 个', style: TextStyle(fontSize: 12.sp, color: sub)),
              const Spacer(),
              TextButton(
                onPressed: () async {
                  await Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const SearchPage()),
                  );
                  _load();
                },
                child: const Text('搜索单词'),
              ),
            ],
          ),
          if (_weak.isEmpty)
            Padding(
              padding: EdgeInsets.symmetric(vertical: 18.h),
              child: Center(
                child: Text('还没有标记“不认识”的单词，保持住！',
                    style: TextStyle(fontSize: 12.sp, color: sub)),
              ),
            )
          else
            ..._weak.take(20).map((w) {
              final record = LocalStore.record(w.id);
              return ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Row(
                  children: [
                    Text(w.word, style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w600)),
                    SizedBox(width: 8.w),
                    Text(w.phonetic, style: TextStyle(fontSize: 11.sp, color: sub)),
                  ],
                ),
                subtitle: Text(w.meaning,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.sp, color: sub)),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(record?.lastResult == 3 ? '不认识' : '',
                        style: TextStyle(fontSize: 10.sp, color: AppColors.danger)),
                    IconButton(
                      icon: const Icon(Icons.volume_up_outlined, size: 19),
                      onPressed: () => AudioService.playWord(w.word),
                    ),
                    IconButton(
                      icon: const Icon(Icons.replay, size: 19),
                      onPressed: () async {
                        await StudyService.addToReviewQueue(w.bookId, w.id);
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('已加入今日复习队列')),
                        );
                      },
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}
