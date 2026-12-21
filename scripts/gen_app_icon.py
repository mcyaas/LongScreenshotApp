"""生成 iOS AppIcon（1024x1024 PNG）。

用法：
    python3 scripts/gen_app_icon.py

输出：
    LongScreenshotApp/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png
"""

from PIL import Image, ImageDraw
import os

SIZE = 1024
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(
    ROOT,
    "LongScreenshotApp",
    "Assets.xcassets",
    "AppIcon.appiconset",
    "AppIcon-1024.png",
)

# 背景竖向渐变
top = (47, 155, 255)
bottom = (18, 99, 214)
img = Image.new("RGBA", (SIZE, SIZE), top)
px = img.load()
for y in range(SIZE):
    t = y / (SIZE - 1)
    r = int(top[0] + (bottom[0] - top[0]) * t)
    g = int(top[1] + (bottom[1] - top[1]) * t)
    b = int(top[2] + (bottom[2] - top[2]) * t)
    for x in range(SIZE):
        px[x, y] = (r, g, b, 255)

draw = ImageDraw.Draw(img)

CARD_W, CARD_H = 340, 580
CX, CY = SIZE // 2, SIZE // 2
RX, RY = CX - CARD_W // 2, CY - CARD_H // 2


def card(x, y, alpha, radius=54):
    draw.rounded_rectangle(
        [x, y, x + CARD_W, y + CARD_H],
        radius=radius,
        fill=(255, 255, 255, alpha),
    )


# 后层两张卡片，左上方错位，表现多帧拼接
card(RX - 36, RY - 36, 62)
card(RX + 16, RY - 16, 112)
card(RX, RY, 255)

# 前层卡片内的蓝色照片框
blue = (18, 99, 214, 255)
FW, FH = 236, 176
FX, FY = CX - FW // 2, CY - FH // 2
draw.rounded_rectangle([FX, FY, FX + FW, FY + FH], radius=28, fill=blue)

# 白色太阳
draw.ellipse([FX + 34, FY + 30, FX + 82, FY + 78], fill=(255, 255, 255, 255))
# 白色山丘
hills = [
    (FX, FY + FH),
    (CX - 34, CY + 6),
    (CX + 18, CY - 22),
    (FX + FW, FY + FH - 34),
    (FX + FW, FY + FH),
]
draw.polygon(hills, fill=(255, 255, 255, 255))

os.makedirs(os.path.dirname(OUT), exist_ok=True)
img.save(OUT, "PNG")
print("saved", OUT, os.path.getsize(OUT))
