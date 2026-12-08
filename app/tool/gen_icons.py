#!/usr/bin/env python
# -*- coding: utf-8 -*-
"""
生成应用图标（launcher icon）

设计：深蓝渐变圆角底 + 白色「词」字 + 右下角记忆曲线弧线
输出：
  android/app/src/main/res/mipmap-*/ic_launcher.png         普通图标（含圆角）
  android/app/src/main/res/mipmap-*/ic_launcher_round.png   圆形图标
  android/app/src/main/res/mipmap-*/ic_launcher_foreground.png 自适应图标前景（透明底）
  dist/icon-512.png                                         应用商店用大图

用法：python tool/gen_icons.py
"""

import os

from PIL import Image, ImageDraw, ImageFilter, ImageFont

# 项目根（本脚本位于 app/tool/）
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RES = os.path.join(ROOT, "android", "app", "src", "main", "res")
DIST = os.path.join(os.path.dirname(ROOT), "dist")

FONT_PATH = "C:/Windows/Fonts/msyhbd.ttc"  # 微软雅黑 Bold
C_TOP = (85, 130, 255)      # #5582FF
C_BOTTOM = (23, 38, 110)    # #17266E

# 各密度对应 mipmap 目录与图标边长（48dp）
DENSITIES = {
    "mdpi": 48,
    "hdpi": 72,
    "xhdpi": 96,
    "xxhdpi": 144,
    "xxxhdpi": 192,
}


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def gradient(size):
    """对角渐变底图"""
    img = Image.new("RGB", (size, size))
    px = img.load()
    for y in range(size):
        for x in range(size):
            t = (x / size * 0.45 + y / size * 0.55)
            px[x, y] = lerp(C_TOP, C_BOTTOM, min(1.0, t))
    return img


def draw_highlight(img, size):
    """左上角柔和高光，让纯色渐变不那么平（高光需模糊，否则边缘会有可见硬边）"""
    overlay = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(overlay)
    r = size * 0.62
    d.ellipse([-r * 0.5, -r * 0.62, r * 0.5, r * 0.3], fill=(255, 255, 255, 30))
    overlay = overlay.filter(ImageFilter.GaussianBlur(size * 0.10))
    img.alpha_composite(overlay)


def draw_glyph(img, size, box_ratio=0.52, color=(255, 255, 255, 255)):
    """在给定图片中央绘制「词」字"""
    draw = ImageDraw.Draw(img)
    target = size * box_ratio
    font = ImageFont.truetype(FONT_PATH, int(target), index=0)
    bbox = draw.textbbox((0, 0), "词", font=font)
    w, h = bbox[2] - bbox[0], bbox[3] - bbox[1]
    pos = ((size - w) / 2 - bbox[0], (size - h) / 2 - bbox[1])
    draw.text(pos, "词", font=font, fill=color)


def rounded_mask(size, radius_ratio=0.22):
    mask = Image.new("L", (size, size), 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        [0, 0, size - 1, size - 1], radius=int(size * radius_ratio), fill=255
    )
    return mask


def circle_mask(size):
    mask = Image.new("L", (size, size), 0)
    ImageDraw.Draw(mask).ellipse([0, 0, size - 1, size - 1], fill=255)
    return mask


def make_icon(size, shape="rounded"):
    """普通图标：渐变底 + 左上高光 + 白色「词」，按形状裁切"""
    base = gradient(size).convert("RGBA")
    draw_highlight(base, size)
    draw_glyph(base, size, box_ratio=0.52)
    mask = rounded_mask(size) if shape == "rounded" else circle_mask(size)
    out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    out.paste(base, (0, 0), mask)
    return out


def make_foreground(size):
    """自适应图标前景：透明底 + 字（控制在安全区 66% 内）"""
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw_glyph(img, size, box_ratio=0.40)
    return img


def main():
    os.makedirs(DIST, exist_ok=True)
    for density, size in DENSITIES.items():
        d = os.path.join(RES, f"mipmap-{density}")
        os.makedirs(d, exist_ok=True)
        make_icon(size).save(os.path.join(d, "ic_launcher.png"))
        make_icon(size, shape="circle").save(os.path.join(d, "ic_launcher_round.png"))
        # 自适应前景是 108dp，比图标本身大 1.5 倍
        make_foreground(int(size * 1.5)).save(os.path.join(d, "ic_launcher_foreground.png"))
        print(f"mipmap-{density}: {size}px 完成")

    make_icon(512).save(os.path.join(DIST, "icon-512.png"))
    print("dist/icon-512.png 完成")


if __name__ == "__main__":
    main()
