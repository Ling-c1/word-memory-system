import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../core/app_theme.dart';

/// 【醒目播放按钮】学习 / 复习 / 拼写三处共用
/// ------------------------------------------------------------------
/// 蓝色渐变圆形按钮 + 外发光投影，按压回缩到 0.92，和拼写卡片里的那颗一致，
/// 保证「哪里能听发音」在整个 App 里长得一模一样。
/// [size] 传设计稿像素直径，内部乘 .w 适配；[dark] 只影响描边与投影浓度。
/// ------------------------------------------------------------------
class SoundPlayButton extends StatefulWidget {
  final VoidCallback onTap;

  /// 直径（设计稿 390 宽下的像素）
  final double size;

  /// 是否放在深玻璃卡片上（深底描边更亮、投影更重）
  final bool dark;

  /// 无障碍语义标签
  final String semanticLabel;

  const SoundPlayButton({
    super.key,
    required this.onTap,
    this.size = 54,
    this.dark = true,
    this.semanticLabel = '播放读音',
  });

  @override
  State<SoundPlayButton> createState() => _SoundPlayButtonState();
}

class _SoundPlayButtonState extends State<SoundPlayButton> {
  bool _pressed = false;

  void _setPressed(bool v) {
    if (_pressed == v) return;
    setState(() => _pressed = v);
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.size.w;
    return Semantics(
      button: true,
      label: widget.semanticLabel,
      child: GestureDetector(
        // opaque：卡片本身也有 onTap，这里必须吃掉点击，不能穿透去翻面
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _setPressed(true),
        onTapUp: (_) => _setPressed(false),
        onTapCancel: () => _setPressed(false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _pressed ? 0.92 : 1,
          duration: const Duration(milliseconds: 110),
          curve: Curves.easeOut,
          child: Container(
            width: d,
            height: d,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF6E9BFF), AppColors.primary],
              ),
              border: Border.all(
                color: Colors.white.withOpacity(widget.dark ? 0.20 : 0.55),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color:
                      AppColors.primary.withOpacity(widget.dark ? 0.42 : 0.30),
                  blurRadius: 18,
                  offset: const Offset(0, 7),
                ),
              ],
            ),
            child: Icon(
              Icons.volume_up_rounded,
              size: d * 0.46,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}
