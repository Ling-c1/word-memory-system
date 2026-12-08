import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../core/app_theme.dart';
import '../models/word.dart';
import '../services/ab_scheduler.dart';
import '../services/tts_service.dart';
import 'sound_play_button.dart';

/// 【AB 间隔调度 · 卡片翻转组件】
/// ------------------------------------------------------------------
/// 一张深色磨砂卡片，两种正面 + 一个答案背面：
///   · A 阶段正面（英→中）：大字英文 + 音标
///   · B 阶段正面（中→英）：大字中文释义
///   · 背面（答题后自动翻到这里）：英文 + 音标 + 释义 + 例句
/// 3D 翻转用 Matrix4.rotateY 实现，超过 90° 时换成背面并把背面再翻 180°，
/// 避免镜像文字；动画进度由外部 AnimationController 驱动，
/// 这样背词页可以精确控制「自动翻面看答案 → 再翻回正面切下一词」的节奏。
/// ------------------------------------------------------------------
class ReviewFlipCard extends StatelessWidget {
  final Word word;
  final AbPhase phase;

  /// 0 = 正面（出题） / 1 = 背面（答案）
  final Animation<double> animation;

  /// 是否已在生词本
  final bool inNotebook;

  /// 本次答题结果（null 表示还没作答）
  final bool? answeredKnown;

  final VoidCallback onTap;
  final VoidCallback onToggleNotebook;

  /// 【醒目播放按钮】A 阶段正面与答案面都放一颗大号发音按钮
  /// B 阶段（中→英）故意不放：先念出来就把答案泄了
  final VoidCallback onPlay;

  const ReviewFlipCard({
    super.key,
    required this.word,
    required this.phase,
    required this.animation,
    required this.onTap,
    required this.onToggleNotebook,
    required this.onPlay,
    this.inNotebook = false,
    this.answeredKnown,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedBuilder(
        animation: animation,
        builder: (context, _) {
          final angle = animation.value * math.pi;
          final showBack = angle > math.pi / 2;
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.0012)
              ..rotateY(angle),
            child: showBack
                ? Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()..rotateY(math.pi),
                    child: _back(context),
                  )
                : _front(context),
          );
        },
      ),
    );
  }

  /// 深色磨砂外壳（深色模式与浅色模式统一：都是深玻璃 + 白字）
  Widget _shell(BuildContext context, Widget child) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(26.r),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26.r),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xF21C2230), Color(0xF210131C)],
            ),
            border: Border.all(color: Colors.white.withOpacity(0.10), width: 1),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0B0E15).withOpacity(0.35),
                blurRadius: 26,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }

  Widget _front(BuildContext context) {
    return _shell(
      context,
      Padding(
        padding: EdgeInsets.symmetric(horizontal: 22.w, vertical: 16.h),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _topBar(context),
            Expanded(
              child: Center(
                child: phase == AbPhase.a ? _frontA() : _frontB(),
              ),
            ),
            Center(
              child: Text(
                phase == AbPhase.a ? '轻触卡片查看释义' : '先在脑中回忆英文，答完可听发音',
                style: TextStyle(
                    fontSize: 11.sp, color: Colors.white.withOpacity(0.35)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// A 阶段正面：英文 + 音标 + 醒目播放按钮
  Widget _frontA() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          word.word,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 38.sp,
            fontWeight: FontWeight.w700,
            color: Colors.white,
            height: 1.15,
            letterSpacing: 0.3,
          ),
        ),
        SizedBox(height: 10.h),
        if (word.phonetic.trim().isNotEmpty)
          Text(
            word.phonetic,
            style: TextStyle(
                fontSize: 14.sp, color: Colors.white.withOpacity(0.5)),
          ),
        SizedBox(height: 18.h),
        // 【醒目播放按钮】蓝色渐变圆形按钮 + 文字说明，一眼能看到、单手能按到
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SoundPlayButton(onTap: onPlay, size: 58),
            SizedBox(width: 12.w),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('听发音',
                    style: TextStyle(
                        fontSize: 13.5.sp,
                        fontWeight: FontWeight.w700,
                        color: Colors.white)),
                SizedBox(height: 2.h),
                Text('听不清可以反复点',
                    style: TextStyle(
                        fontSize: 10.5.sp,
                        color: Colors.white.withOpacity(0.45))),
              ],
            ),
          ],
        ),
      ],
    );
  }

  /// B 阶段正面：中文释义（可能较长，限制行数并允许收缩）
  Widget _frontB() {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 4.w),
      child: Text(
        word.meaning,
        textAlign: TextAlign.center,
        maxLines: 7,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 23.sp,
          height: 1.55,
          fontWeight: FontWeight.w600,
          color: Colors.white,
        ),
      ),
    );
  }

  Widget _back(BuildContext context) {
    return _shell(
      context,
      Padding(
        padding: EdgeInsets.symmetric(horizontal: 22.w, vertical: 16.h),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _topBar(context),
            SizedBox(height: 6.h),
            // 答案面也给一颗播放按钮：对完答案还能再听一遍
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        word.word,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 27.sp,
                            fontWeight: FontWeight.w700,
                            color: Colors.white),
                      ),
                      SizedBox(height: 4.h),
                      Text(
                        word.phonetic.trim().isEmpty ? '/ /' : word.phonetic,
                        style: TextStyle(
                            fontSize: 12.5.sp,
                            color: Colors.white.withOpacity(0.5)),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 10.w),
                SoundPlayButton(onTap: onPlay, size: 42),
              ],
            ),
            SizedBox(height: 12.h),
            Divider(height: 1, color: Colors.white.withOpacity(0.1)),
            SizedBox(height: 14.h),
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      word.meaning,
                      style: TextStyle(
                        fontSize: 16.5.sp,
                        height: 1.6,
                        fontWeight: FontWeight.w500,
                        color: Colors.white,
                      ),
                    ),
                    if (word.sentence.trim().isNotEmpty) ...[
                      SizedBox(height: 16.h),
                      GestureDetector(
                        onTap: () => TtsService.speak(word.sentence),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: EdgeInsets.only(top: 3.h),
                              child: Icon(Icons.graphic_eq,
                                  size: 15,
                                  color: Colors.white.withOpacity(0.45)),
                            ),
                            SizedBox(width: 6.w),
                            Expanded(
                              child: Text(
                                word.sentence,
                                style: TextStyle(
                                    fontSize: 13.sp,
                                    height: 1.55,
                                    color: Colors.white.withOpacity(0.78)),
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: 6.h),
                      Text(
                        word.sentenceCn,
                        style: TextStyle(
                            fontSize: 12.sp,
                            height: 1.5,
                            color: Colors.white.withOpacity(0.42)),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (answeredKnown != null) ...[
              SizedBox(height: 8.h),
              _feedbackBadge(answeredKnown!),
            ],
          ],
        ),
      ),
    );
  }

  /// 答题后的结果提示（背面上的一条小胶囊）
  Widget _feedbackBadge(bool known) {
    final color = known ? AppColors.success : AppColors.warning;
    final text = known ? '认识 · 已通过本阶段' : '不认识 · 稍后再来一次';
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 7.h),
      decoration: BoxDecoration(
        color: color.withOpacity(0.16),
        borderRadius: BorderRadius.circular(20.r),
        border: Border.all(color: color.withOpacity(0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(known ? Icons.check_circle_outline : Icons.refresh_rounded,
              size: 14, color: color),
          SizedBox(width: 6.w),
          Text(text, style: TextStyle(fontSize: 11.5.sp, color: color)),
        ],
      ),
    );
  }

  /// 顶部：阶段标签 + 生词本星标 + 朗读
  Widget _topBar(BuildContext context) {
    return Row(
      children: [
        Container(
          padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
          decoration: BoxDecoration(
            color: (phase == AbPhase.a ? AppColors.primary : AppColors.warning)
                .withOpacity(0.18),
            borderRadius: BorderRadius.circular(20.r),
          ),
          child: Text(
            phase.title,
            style: TextStyle(
              fontSize: 10.5.sp,
              fontWeight: FontWeight.w600,
              color: phase == AbPhase.a
                  ? const Color(0xFF9EB8FF)
                  : const Color(0xFFFFC978),
            ),
          ),
        ),
        const Spacer(),
        // 【生词本模块】卡片星标：一键加入 / 移出生词本
        IconButton(
          visualDensity: VisualDensity.compact,
          tooltip: inNotebook ? '移出生词本' : '加入生词本',
          onPressed: onToggleNotebook,
          icon: Icon(
            inNotebook ? Icons.star_rounded : Icons.star_border_rounded,
            size: 24,
            color: inNotebook
                ? const Color(0xFFFFB74D)
                : Colors.white.withOpacity(0.45),
          ),
        ),
      ],
    );
  }
}
