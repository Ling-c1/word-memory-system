import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../core/app_theme.dart';
import '../models/word.dart';
import '../services/audio_service.dart';
import '../services/tts_service.dart';

/// 背诵卡片：正面英文 + 音标，翻面展示释义、例句、配图（无图自动隐藏图片区）
class WordCard extends StatelessWidget {
  final Word word;
  final Animation<double> animation;
  final bool isFavorite;
  final bool isMastered;
  final VoidCallback onTap;
  final VoidCallback onToggleFavorite;
  final VoidCallback onToggleMastered;

  const WordCard({
    super.key,
    required this.word,
    required this.animation,
    required this.onTap,
    required this.onToggleFavorite,
    required this.onToggleMastered,
    this.isFavorite = false,
    this.isMastered = false,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        final angle = animation.value * math.pi;
        final showBack = angle > math.pi / 2;
        return GestureDetector(
          onTap: onTap,
          child: Transform(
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
          ),
        );
      },
    );
  }

  Widget _cardShell(BuildContext context, Widget child) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: dark ? AppColors.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(24.r),
        boxShadow: dark
            ? null
            : [
                BoxShadow(
                  color: const Color(0xFF1F2D5A).withOpacity(0.07),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                )
              ],
      ),
      child: child,
    );
  }

  /// 正面：英文 + 音标 + 朗读
  Widget _front(BuildContext context) {
    return _cardShell(
      context,
      Padding(
        padding: EdgeInsets.symmetric(horizontal: 22.w, vertical: 18.h),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _topActions(context),
            Expanded(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      word.word,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 36.sp, fontWeight: FontWeight.w700, letterSpacing: 0.4),
                    ),
                    SizedBox(height: 10.h),
                    Text(
                      word.phonetic.isEmpty ? '/ /' : word.phonetic,
                      style: TextStyle(fontSize: 15.sp, color: AppTheme.subText(context)),
                    ),
                    SizedBox(height: 22.h),
                    GestureDetector(
                      onTap: () => AudioService.playWord(word.word),
                      child: Container(
                        padding: EdgeInsets.symmetric(horizontal: 18.w, vertical: 10.h),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(30.r),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.volume_up_rounded, size: 18, color: AppColors.primary),
                            SizedBox(width: 6.w),
                            Text('朗读单词', style: TextStyle(fontSize: 13.sp, color: AppColors.primary)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Center(
              child: Text('轻触卡片查看释义 · 左右滑动切词',
                  style: TextStyle(fontSize: 11.sp, color: AppTheme.subText(context))),
            ),
          ],
        ),
      ),
    );
  }

  /// 反面：释义 + 例句 + 例句翻译 + 配图
  Widget _back(BuildContext context) {
    final sub = AppTheme.subText(context);
    return _cardShell(
      context,
      Padding(
        padding: EdgeInsets.symmetric(horizontal: 22.w, vertical: 18.h),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _topActions(context),
            Text(word.word, style: TextStyle(fontSize: 22.sp, fontWeight: FontWeight.w700)),
            SizedBox(height: 4.h),
            Text(word.phonetic, style: TextStyle(fontSize: 12.sp, color: sub)),
            SizedBox(height: 12.h),
            Divider(height: 1, color: sub.withOpacity(0.15)),
            SizedBox(height: 14.h),
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(word.meaning,
                        style: TextStyle(fontSize: 17.sp, height: 1.55, fontWeight: FontWeight.w500)),
                    if (word.sentence.isNotEmpty) ...[
                      SizedBox(height: 16.h),
                      GestureDetector(
                        onTap: () => TtsService.speak(word.sentence),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: EdgeInsets.only(top: 3.h),
                              child: const Icon(Icons.graphic_eq, size: 15, color: AppColors.primary),
                            ),
                            SizedBox(width: 6.w),
                            Expanded(
                              child: Text(word.sentence,
                                  style: TextStyle(fontSize: 13.5.sp, height: 1.55)),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: 6.h),
                      Text(word.sentenceCn, style: TextStyle(fontSize: 12.5.sp, height: 1.5, color: sub)),
                    ],
                    // 无配图时整块隐藏
                    if (word.hasImage) ...[
                      SizedBox(height: 16.h),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(16.r),
                        child: Image.network(
                          word.imageUrl!,
                          height: 130.h,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _topActions(BuildContext context) {
    final sub = AppTheme.subText(context);
    return Row(
      children: [
        if (isMastered)
          Container(
            padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
            decoration: BoxDecoration(
              color: AppColors.success.withOpacity(0.12),
              borderRadius: BorderRadius.circular(20.r),
            ),
            child: Text('熟词', style: TextStyle(fontSize: 10.sp, color: AppColors.success)),
          ),
        const Spacer(),
        IconButton(
          visualDensity: VisualDensity.compact,
          icon: Icon(
            isFavorite ? Icons.bookmark : Icons.bookmark_border,
            size: 21,
            color: isFavorite ? AppColors.warning : sub,
          ),
          onPressed: onToggleFavorite,
        ),
        IconButton(
          visualDensity: VisualDensity.compact,
          icon: Icon(Icons.verified_outlined, size: 21, color: isMastered ? AppColors.success : sub),
          onPressed: onToggleMastered,
        ),
      ],
    );
  }
}
