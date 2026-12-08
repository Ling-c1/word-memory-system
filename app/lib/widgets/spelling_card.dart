import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../core/app_theme.dart';
import '../models/word.dart';
import 'sound_play_button.dart';

/// 【拼写练习 · 拼写卡片】
/// ------------------------------------------------------------------
/// 一张毛玻璃卡片：给出中文释义，让用户把英文**拼出来**。
/// 校验时机（严格按产品规则）：
///   · 输入字母数达到目标词长度 → 立即自动校验（相当于「拼写完成」）；
///   · 也可以主动点键盘上的「完成 / 回车」触发校验；
///   · 拼对 → 卡片保持锁定，等用户自己点「下一个」，绝不自动跳词；
///   · 拼错 → 在输入框正下方显示正确拼写；
///   · 用户重新输入时，正确拼写提示**立即消失**（回到未校验状态）。
///
/// 配色跟随当前深浅模式（深色深玻璃 + 白字 / 浅色浅玻璃 + 深字），
/// 与底部毛玻璃导航同一套语言：大圆角、1px 高光描边、真实高斯模糊。
/// ------------------------------------------------------------------
class SpellingCard extends StatefulWidget {
  final Word word;

  /// 点击卡片里的大播放按钮
  final VoidCallback onPlay;

  /// 校验结果回传：true = 已拼对（或已看答案），可以进入下一个
  final ValueChanged<bool> onSolved;

  const SpellingCard({
    super.key,
    required this.word,
    required this.onPlay,
    required this.onSolved,
  });

  @override
  State<SpellingCard> createState() => _SpellingCardState();
}

/// 校验状态
enum _CheckState { idle, correct, wrong }

class _SpellingCardState extends State<SpellingCard> {
  final _ctrl = TextEditingController();
  final _focus = FocusNode();

  _CheckState _state = _CheckState.idle;

  /// 同一个词连续拼错的次数（≥2 才给「看答案」出口，避免卡死）
  int _wrongTries = 0;

  /// 是否已经点过「看答案」
  bool _revealed = false;

  /// 上一次已校验过的文本（避免同一串输入重复弹提示）
  String _lastChecked = '';

  /// 参与比较的「有效字符」：只保留字母数字并小写
  /// 这样 a/an、give up、well-known 这类词条，用户敲不敲符号都算对
  String get _targetKey => _keyOf(widget.word.word);

  static String _keyOf(String s) =>
      s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

  @override
  void initState() {
    super.initState();
    // 用监听器而不是 TextField.onChanged：点「看答案」时程序写入的文字也能走同一条逻辑
    _ctrl.addListener(_onChanged);
  }

  @override
  void dispose() {
    _ctrl.removeListener(_onChanged);
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onChanged() {
    // 已拼对：输入框锁定，不再响应
    if (_state == _CheckState.correct) return;

    // 【重新输入 → 正确拼写提示自动消失】
    if (_state == _CheckState.wrong) {
      setState(() => _state = _CheckState.idle);
    }

    final text = _ctrl.text;
    if (text == _lastChecked) return;
    // 拼写完成（字符数达到目标词长度）→ 触发校验
    if (_targetKey.isNotEmpty && _keyOf(text).length >= _targetKey.length) {
      _validate();
    }
  }

  void _validate() {
    if (_state == _CheckState.correct) return;
    _lastChecked = _ctrl.text;
    final ok = _revealed || _keyOf(_ctrl.text) == _targetKey;
    setState(() => _state = ok ? _CheckState.correct : _CheckState.wrong);
    if (!ok) _wrongTries += 1;
    widget.onSolved(ok);
    // 拼对后收起键盘，把「下一个」按钮露出来
    if (ok) _focus.unfocus();
  }

  /// 连续拼错两次后的兜底出口：直接看答案（不算拼对，但可以继续）
  void _reveal() {
    setState(() {
      _revealed = true;
      _state = _CheckState.correct;
    });
    final w = widget.word.word;
    _ctrl.value = TextEditingValue(
      text: w,
      selection: TextSelection.collapsed(offset: w.length),
    );
    widget.onSolved(true);
    _focus.unfocus();
  }

  @override
  Widget build(BuildContext context) {
    final p = _Palette(Theme.of(context).brightness == Brightness.dark);
    return ClipRRect(
      borderRadius: BorderRadius.circular(26.r),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26.r),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: p.gradient,
            ),
            border: Border.all(color: p.border, width: 1),
            boxShadow: [
              BoxShadow(
                color: p.shadow,
                blurRadius: 26,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(20.w, 16.h, 20.w, 16.h),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _topBar(p),
                Expanded(child: _body(p)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /* ==================== 顶部：标签 + 播放按钮说明 ==================== */

  Widget _topBar(_Palette p) {
    return Row(
      children: [
        Container(
          padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
          decoration: BoxDecoration(
            color: AppColors.primary.withOpacity(0.18),
            borderRadius: BorderRadius.circular(20.r),
          ),
          child: Text(
            '拼写 · 看中文写英文',
            style: TextStyle(
              fontSize: 10.5.sp,
              fontWeight: FontWeight.w600,
              color: p.dark ? const Color(0xFF9EB8FF) : AppColors.primary,
            ),
          ),
        ),
        const Spacer(),
        Icon(Icons.keyboard_alt_outlined, size: 16.w, color: p.sub),
        SizedBox(width: 5.w),
        Text('拼完自动校验', style: TextStyle(fontSize: 10.5.sp, color: p.sub)),
      ],
    );
  }

  /* ==================== 主内容 ==================== */

  Widget _body(_Palette p) {
    // 键盘弹出时卡片会变矮，内容放进可滚动区域，永远不会溢出
    return LayoutBuilder(
      builder: (context, c) {
        return SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: c.maxHeight),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                SizedBox(height: 8.h),
                _prompt(p),
                SizedBox(height: 16.h),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _input(p),
                    SizedBox(height: 10.h),
                    _hint(p),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// 中文释义 + 音标 + 醒目播放按钮
  Widget _prompt(_Palette p) {
    return Column(
      children: [
        Text(
          widget.word.meaning,
          textAlign: TextAlign.center,
          maxLines: 3,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 21.sp,
            height: 1.45,
            fontWeight: FontWeight.w700,
            color: p.title,
          ),
        ),
        if (widget.word.phonetic.trim().isNotEmpty) ...[
          SizedBox(height: 10.h),
          Text(
            widget.word.phonetic,
            style: TextStyle(fontSize: 13.sp, color: p.sub),
          ),
        ],
        SizedBox(height: 16.h),
        // 【醒目播放按钮】蓝色渐变圆形按钮 + 文字说明，一眼能看到
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SoundPlayButton(
              onTap: widget.onPlay,
              dark: p.dark,
              size: 54,
            ),
            SizedBox(width: 10.w),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '听发音',
                  style: TextStyle(
                    fontSize: 13.sp,
                    fontWeight: FontWeight.w700,
                    color: p.title,
                  ),
                ),
                SizedBox(height: 2.h),
                Text(
                  '听不清可以反复点',
                  style: TextStyle(fontSize: 10.5.sp, color: p.sub),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  /// 输入框
  Widget _input(_Palette p) {
    final correct = _state == _CheckState.correct;
    final wrong = _state == _CheckState.wrong;
    final borderColor = correct
        ? AppColors.success
        : wrong
            ? AppColors.danger
            : (p.dark ? Colors.white.withOpacity(0.14) : Colors.black.withOpacity(0.10));

    return TextField(
      controller: _ctrl,
      focusNode: _focus,
      readOnly: correct,
      autocorrect: false,
      enableSuggestions: false,
      textInputAction: TextInputAction.done,
      onSubmitted: (_) => _validate(),
      keyboardType: TextInputType.text,
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: 22.sp,
        height: 1.2,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.5,
        color: p.title,
      ),
      decoration: InputDecoration(
        hintText: '在这里拼写…',
        hintStyle: TextStyle(
          fontSize: 15.sp,
          letterSpacing: 0,
          fontWeight: FontWeight.w400,
          color: p.sub.withOpacity(0.8),
        ),
        isDense: true,
        contentPadding: EdgeInsets.symmetric(vertical: 15.h, horizontal: 12.w),
        filled: true,
        fillColor: p.fieldFill,
        suffixIcon: correct
            ? Icon(Icons.check_circle_rounded, color: AppColors.success, size: 20.w)
            : null,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14.r),
          borderSide: BorderSide(color: borderColor, width: 1.2),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14.r),
          borderSide: BorderSide(
            color: correct ? AppColors.success : AppColors.primary,
            width: 1.6,
          ),
        ),
      ),
    );
  }

  /* ==================== 输入框下方：校验提示 ==================== */

  Widget _hint(_Palette p) {
    return SizedBox(
      height: 64.h,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 180),
        child: _hintContent(p),
      ),
    );
  }

  Widget _hintContent(_Palette p) {
    if (_state == _CheckState.wrong) {
      // 【拼写错误 → 输入框下方显示正确拼写】
      return Container(
        key: const ValueKey('wrong'),
        width: double.infinity,
        padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
        decoration: BoxDecoration(
          color: AppColors.danger.withOpacity(p.dark ? 0.14 : 0.09),
          borderRadius: BorderRadius.circular(14.r),
          border: Border.all(color: AppColors.danger.withOpacity(0.35)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              children: [
                Icon(Icons.cancel_outlined, size: 13.w, color: AppColors.danger),
                SizedBox(width: 5.w),
                Text(
                  '正确拼写',
                  style: TextStyle(
                    fontSize: 10.5.sp,
                    color: AppColors.danger,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            SizedBox(height: 2.h),
            Text(
              widget.word.word,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 18.sp,
                height: 1.2,
                letterSpacing: 1.2,
                fontWeight: FontWeight.w800,
                color: p.title,
              ),
            ),
          ],
        ),
      );
    }

    if (_state == _CheckState.correct) {
      return Container(
        key: const ValueKey('correct'),
        width: double.infinity,
        padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
        decoration: BoxDecoration(
          color: AppColors.success.withOpacity(p.dark ? 0.16 : 0.10),
          borderRadius: BorderRadius.circular(14.r),
          border: Border.all(color: AppColors.success.withOpacity(0.35)),
        ),
        child: Row(
          children: [
            Icon(Icons.check_circle_rounded, size: 16.w, color: AppColors.success),
            SizedBox(width: 7.w),
            Expanded(
              child: Text(
                _revealed ? '已显示答案，点下方按钮继续' : '拼写正确，点下方按钮进入下一个',
                style: TextStyle(
                  fontSize: 12.sp,
                  height: 1.4,
                  color: AppColors.success,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      );
    }

    // 未校验：连续拼错两次给一个「看答案」出口，避免同一个词卡死
    if (_wrongTries >= 2) {
      return Center(
        key: const ValueKey('reveal'),
        child: TextButton.icon(
          onPressed: _reveal,
          icon: Icon(Icons.lightbulb_outline, size: 16.w, color: p.sub),
          label: Text(
            '实在想不起来，看答案',
            style: TextStyle(fontSize: 12.sp, color: p.sub),
          ),
          style: TextButton.styleFrom(
            foregroundColor: p.sub,
            padding: EdgeInsets.symmetric(horizontal: 10.w),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ),
      );
    }

    return Align(
      key: const ValueKey('idle'),
      alignment: Alignment.centerLeft,
      child: Text(
        '提示：中文对应的英文，拼完自动判断对错',
        style: TextStyle(fontSize: 11.sp, color: p.sub.withOpacity(0.75)),
      ),
    );
  }
}

/* ==================== 播放按钮 ==================== */
// 已抽到 widgets/sound_play_button.dart，学习 / 复习 / 拼写三处共用同一颗按钮

/* ==================== 配色 ==================== */

class _Palette {
  final bool dark;

  const _Palette(this.dark);

  /// 深色：深烟灰玻璃；浅色：白玻璃（不是深玻璃，浅底配深字才看得清）
  List<Color> get gradient => dark
      ? const [Color(0xF21C2230), Color(0xF210131C)]
      : const [Color(0xFBFFFFFF), Color(0xF1E9EEF8)];

  Color get border =>
      dark ? Colors.white.withOpacity(0.10) : Colors.white.withOpacity(0.85);

  Color get title => dark ? Colors.white : AppColors.lightText;

  Color get sub =>
      dark ? Colors.white.withOpacity(0.45) : AppColors.lightSubText;

  Color get fieldFill =>
      dark ? Colors.white.withOpacity(0.06) : Colors.black.withOpacity(0.04);

  Color get shadow =>
      dark ? const Color(0xFF0B0E15).withOpacity(0.35) : Colors.black.withOpacity(0.08);
}
