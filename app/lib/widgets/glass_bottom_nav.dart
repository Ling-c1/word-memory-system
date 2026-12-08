import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../core/app_theme.dart';

/// 【毛玻璃底部导航】
/// ------------------------------------------------------------------
/// 视觉规范（与首页 Learn / Review 卡片同一套语言）：
///   · 悬浮在页面底部，左右留边，大圆角（30）
///   · ClipRRect + BackdropFilter 真实高斯模糊，背后内容透出来才像磨砂玻璃
///   · 深色半透明渐变背板 + 1px 白色高光描边，深浅色模式都用深玻璃
///     （浅色模式页面是白底，若用浅玻璃，白字/浅灰图标会看不清）
///   · 选中项图标 + 文字统一蓝色高亮，并带一层淡蓝光斑
///   · 未选中为浅灰色；支持右上角红色数字角标（>99 显示 99+）
///   · 按压有缩放反馈，切换有 180ms 的过渡
/// 使用方：Scaffold(extendBody: true, bottomNavigationBar: GlassBottomNav(...))
/// 因为 extendBody 后内容会延伸到导航下面，各 Tab 页底部需留 ≥100 的 padding，
/// 滚到底时内容不会被永久遮挡。
/// ------------------------------------------------------------------
class GlassNavItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;

  /// 角标数字，0 或 null 不显示
  final int? badge;

  const GlassNavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    this.badge,
  });
}

class GlassBottomNav extends StatelessWidget {
  final int currentIndex;
  final List<GlassNavItem> items;
  final ValueChanged<int> onTap;

  const GlassBottomNav({
    super.key,
    required this.currentIndex,
    required this.items,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    // 浅色模式下用更实的深烟灰，深色模式用透明白，观感统一但可读性都够
    final gradientColors = dark
        ? [Colors.white.withOpacity(0.15), Colors.white.withOpacity(0.05)]
        : [
            const Color(0xFF2C3446).withOpacity(0.88),
            const Color(0xFF171C27).withOpacity(0.82)
          ];

    return SafeArea(
      // 全面屏底部手势条要避开，但不要叠太多留白
      top: false,
      minimum: EdgeInsets.only(bottom: 10.h),
      child: Padding(
        // 悬浮：左右留边
        padding: EdgeInsets.symmetric(horizontal: 14.w),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(30.r),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
            child: Container(
              height: 62.h,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(30.r),
                gradient: LinearGradient(
                  colors: gradientColors,
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                border: Border.all(
                  color: Colors.white.withOpacity(dark ? 0.16 : 0.20),
                  width: 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(dark ? 0.34 : 0.22),
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Row(
                children: [
                  for (int i = 0; i < items.length; i++)
                    Expanded(
                      child: _NavCell(
                        item: items[i],
                        selected: i == currentIndex,
                        onTap: () => onTap(i),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavCell extends StatefulWidget {
  final GlassNavItem item;
  final bool selected;
  final VoidCallback onTap;

  const _NavCell(
      {required this.item, required this.selected, required this.onTap});

  @override
  State<_NavCell> createState() => _NavCellState();
}

class _NavCellState extends State<_NavCell> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    // 选中蓝：深玻璃上比主色再亮一档，避免发灰
    final active = AppColors.navActive;
    final idle = Colors.white.withOpacity(0.44);
    final color = widget.selected ? active : idle;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? 0.92 : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOut,
        child: Stack(
          alignment: Alignment.center,
          children: [
            // 选中项背后的淡蓝光斑
            AnimatedOpacity(
              opacity: widget.selected ? 1 : 0,
              duration: const Duration(milliseconds: 180),
              child: Container(
                width: 52.w,
                height: 34.h,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(17.r),
                  gradient: RadialGradient(
                    colors: [active.withOpacity(0.20), active.withOpacity(0)],
                  ),
                ),
              ),
            ),
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _iconWithBadge(color),
                SizedBox(height: 3.h),
                AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 180),
                  style: TextStyle(
                    fontSize: 10.sp,
                    height: 1.0,
                    color: color,
                    fontWeight:
                        widget.selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                  child: Text(widget.item.label),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// 图标 + 右上角数字角标（红底白字，带深色描边做“挖空”效果）
  Widget _iconWithBadge(Color color) {
    final badge = widget.item.badge ?? 0;
    return SizedBox(
      height: 23.h,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Icon(
            widget.selected ? widget.item.activeIcon : widget.item.icon,
            size: 22.w,
            color: color,
          ),
          if (badge > 0)
            Positioned(
              top: -5.h,
              right: -12.w,
              child: Container(
                constraints: BoxConstraints(minWidth: 16.w),
                padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 1.h),
                decoration: BoxDecoration(
                  color: AppColors.badgeRed,
                  borderRadius: BorderRadius.circular(9.r),
                  border: Border.all(
                    color: const Color(0xFF1E2431).withOpacity(0.9),
                    width: 1.2,
                  ),
                ),
                child: Center(
                  child: Text(
                    badge > 99 ? '99+' : '$badge',
                    style: TextStyle(
                      fontSize: 9.sp,
                      height: 1.25,
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
