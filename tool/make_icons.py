"""生成 Android 启动图标（源图：assets/icon/app_icon_source.jpg，「神」字书法）
------------------------------------------------------------------
用法：python tool/make_icons.py
产出：
  app/android/app/src/main/res/mipmap-*/ic_launcher.png           传统方形图标（圆角、米白纸底）
  app/android/app/src/main/res/mipmap-*/ic_launcher_round.png     圆形图标
  app/android/app/src/main/res/mipmap-*/ic_launcher_foreground.png 自适应图标前景（透明底黑字）
  dist/icon-512.png                                               商店 / 文档用 512 图
  dist/icon-preview.png                                           自适应图标圆形遮罩预览（自检用）

思路：把近白背景转成透明（亮度 → alpha，去掉 JPEG 噪点），裁到字形边界，
再按各密度把字摆到画布中央。自适应前景只占 108dp 画布的 56%，
因为系统遮罩只保证中间 72dp 可见，字再大就会被裁到笔画。
"""
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
APP = ROOT / "app"
RES = APP / "android" / "app" / "src" / "main" / "res"
SRC = APP / "assets" / "icon" / "app_icon_source.jpg"
DIST = ROOT / "dist"

# 米白纸底：源图本身就是白纸黑字，保留一点暖调比纯白更像宣纸
PAPER = (251, 249, 244)
INK = (17, 17, 17)

DENSITIES = {
    "mdpi": 1.0,
    "hdpi": 1.5,
    "xhdpi": 2.0,
    "xxhdpi": 3.0,
    "xxxhdpi": 4.0,
}


def load_glyph() -> Image.Image:
    """把书法字抠成「黑字 + 透明底」，并裁到笔画边界"""
    im = Image.open(SRC).convert("RGB")
    gray = im.convert("L")

    # 亮度越高越透明；低于 18 的差值直接归零，抹掉 JPEG 压缩噪点
    lut = []
    for v in range(256):
        a = 255 - v
        a = 0 if a < 18 else min(255, int((a - 18) * 255 / (255 - 18)))
        lut.append(a)

    alpha = gray.point(lut)
    glyph = Image.new("RGBA", im.size, INK + (0,))
    glyph.putalpha(alpha)
    # 用实墨阈值算边界：图四周有一圈 JPEG 压缩留下的浅灰描边，
    # 按 alpha 算 bbox 会把整张图都算进去，字在图标里就只剩一小点
    hard = gray.point(lambda v: 255 if v < 128 else 0)
    box = hard.getbbox() or glyph.getbbox()
    pad = 6
    box = (
        max(0, box[0] - pad),
        max(0, box[1] - pad),
        min(im.width, box[2] + pad),
        min(im.height, box[3] + pad),
    )
    return glyph.crop(box)


def scaled(glyph: Image.Image, height: int) -> Image.Image:
    w = max(1, round(glyph.width * height / glyph.height))
    return glyph.resize((w, height), Image.LANCZOS)


def paste_center(canvas: Image.Image, glyph: Image.Image, dy: int = 0) -> None:
    x = (canvas.width - glyph.width) // 2
    y = (canvas.height - glyph.height) // 2 + dy
    canvas.alpha_composite(glyph, (x, y))


def rounded_bg(size: int, color=PAPER, radius_ratio=0.22) -> Image.Image:
    canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    mask = Image.new("L", (size, size), 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        (0, 0, size - 1, size - 1), radius=int(size * radius_ratio), fill=255
    )
    canvas.paste(Image.new("RGBA", (size, size), color + (255,)), (0, 0), mask)
    return canvas


def circle_bg(size: int, color=PAPER) -> Image.Image:
    canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    mask = Image.new("L", (size, size), 0)
    ImageDraw.Draw(mask).ellipse((0, 0, size - 1, size - 1), fill=255)
    canvas.paste(Image.new("RGBA", (size, size), color + (255,)), (0, 0), mask)
    return canvas


def main() -> None:
    glyph = load_glyph()
    print(f"字形尺寸 {glyph.width}x{glyph.height}")

    for name, scale in DENSITIES.items():
        folder = RES / f"mipmap-{name}"
        folder.mkdir(parents=True, exist_ok=True)

        # 1) 传统方形：圆角米白底 + 字高 70%
        size = round(48 * scale)
        icon = rounded_bg(size)
        paste_center(icon, scaled(glyph, round(size * 0.70)))
        icon.save(folder / "ic_launcher.png")

        # 2) 圆形：圆形底 + 字高 62%（留出圆弧的内切空间）
        rnd = circle_bg(size)
        paste_center(rnd, scaled(glyph, round(size * 0.62)))
        rnd.save(folder / "ic_launcher_round.png")

        # 3) 自适应前景：108dp 画布，透明底，字高 56%
        fg_size = round(108 * scale)
        fg = Image.new("RGBA", (fg_size, fg_size), (0, 0, 0, 0))
        paste_center(fg, scaled(glyph, round(fg_size * 0.56)))
        fg.save(folder / "ic_launcher_foreground.png")

        print(f"  mipmap-{name}: 方形 {size}px, 前景 {fg_size}px")

    DIST.mkdir(parents=True, exist_ok=True)

    # 4) 商店图 512
    store = rounded_bg(512, radius_ratio=0.22)
    paste_center(store, scaled(glyph, round(512 * 0.70)))
    store.save(DIST / "icon-512.png")

    # 5) 自检预览：自适应图标套上系统圆形 / 方圆遮罩后的样子
    preview = Image.new("RGBA", (512, 256), (248, 248, 250, 255))
    fg108 = Image.new("RGBA", (432, 432), (0, 0, 0, 0))
    paste_center(fg108, scaled(glyph, round(432 * 0.56)))
    for i, mask_kind in enumerate(("circle", "squircle")):
        bg = Image.new("RGBA", (432, 432), PAPER + (255,))
        canvas = Image.alpha_composite(bg, fg108)
        # 只保留中间 72/108 的可见区域
        visible = canvas.crop((54, 54, 378, 378)).resize((220, 220), Image.LANCZOS)
        mask = Image.new("L", (220, 220), 0)
        d = ImageDraw.Draw(mask)
        if mask_kind == "circle":
            d.ellipse((0, 0, 219, 219), fill=255)
        else:
            d.rounded_rectangle((0, 0, 219, 219), radius=64, fill=255)
        tile = Image.new("RGBA", (220, 220), (0, 0, 0, 0))
        tile.paste(visible, (0, 0), mask)
        preview.alpha_composite(tile, (20 + i * 250, 18))
    preview.save(DIST / "icon-preview.png")
    print("已生成 dist/icon-512.png 与 dist/icon-preview.png")


if __name__ == "__main__":
    main()
