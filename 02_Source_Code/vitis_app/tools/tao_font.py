"""Tao font bitmap 8x16 (ASCII 32..126) tu Consolas Bold cua Windows -> src/font8x16.h (NVDLA 5, 2026-11-19).
Chay: python -I -X utf8 <FINAL>/02_source/vitis_app/tools/tao_font.py  (can Pillow; ghi ../src/font8x16.h)"""
import os
from PIL import Image, ImageDraw, ImageFont

W, H = 8, 16
f = ImageFont.truetype(r"C:\Windows\Fonts\consolab.ttf", 14)
out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "src", "font8x16.h")
rows = []
for c in range(32, 127):
    im = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(im)
    l, t, r, b = f.getbbox(chr(c))
    d.text(((W - (r - l)) // 2 - l, 1), chr(c), font=f, fill=255)
    bs = []
    for y in range(H):
        v = 0
        for x in range(W):
            if im.getpixel((x, y)) >= 110:
                v |= 0x80 >> x
        bs.append(v)
    rows.append((c, bs))
with open(out, "w", newline="\n") as o:
    o.write("/* font8x16.h - ASCII 32..126, 8x16, bit7 = cot trai. Sinh boi tools/tao_font.py (Consolas Bold 14). */\n")
    o.write("#ifndef FONT8X16_H\n#define FONT8X16_H\n#include <stdint.h>\n#define FONT_W 8\n#define FONT_H 16\n")
    o.write("static const uint8_t font8x16[95][16] = {\n")
    for c, bs in rows:
        ch = chr(c).replace("\\", "bs").replace("*/", "")
        o.write("\t{%s}, /* %s */\n" % (",".join("0x%02x" % v for v in bs), ch if c != 47 else "slash"))
    o.write("};\n#endif\n")
# xem thu
for c, bs in rows:
    if chr(c) in "p0.":
        print(chr(c)); print("\n".join(format(v, "08b").replace("0", ".").replace("1", "#") for v in bs))
