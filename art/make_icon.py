import math, os, sys
from PIL import Image, ImageDraw, ImageFilter, ImageChops

S = 1024          # draw big, then downsample for smooth edges
C = S // 2

def radial(size, inner, outer, center=None, radius=None, power=1.0):
    w, h = size
    cx, cy = center or (w / 2, h / 2)
    r = radius or min(w, h) / 2
    img = Image.new("RGBA", size)
    px = img.load()
    for y in range(h):
        for x in range(w):
            t = min(1.0, math.hypot(x - cx, y - cy) / r) ** power
            px[x, y] = tuple(int(inner[i] + (outer[i] - inner[i]) * t) for i in range(4))
    return img

def linear(size, top, bottom, angle=0):
    w, h = size
    img = Image.new("RGBA", size)
    px = img.load()
    ca, sa = math.cos(math.radians(angle)), math.sin(math.radians(angle))
    for y in range(h):
        for x in range(w):
            t = ((x - w / 2) * sa + (y - h / 2) * ca) / (max(w, h)) + 0.5
            t = max(0, min(1, t))
            px[x, y] = tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(4))
    return img

def circle_mask(r, cx=C, cy=C):
    m = Image.new("L", (S, S), 0)
    ImageDraw.Draw(m).ellipse((cx - r, cy - r, cx + r, cy + r), fill=255)
    return m

def paste_masked(base, layer, mask):
    base.alpha_composite(Image.composite(layer, Image.new("RGBA", (S, S)), mask))

img = Image.new("RGBA", (S, S), (0, 0, 0, 0))

# 1. Soft drop shadow
sh = Image.new("RGBA", (S, S))
ImageDraw.Draw(sh).ellipse((40, 60, S - 40, S - 20), fill=(0, 0, 0, 170))
img.alpha_composite(sh.filter(ImageFilter.GaussianBlur(24)))

# 2. Bronze outer ring
R_OUT, R_RING = 470, 420
paste_masked(img, linear((S, S), (250, 214, 140, 255), (110, 62, 20, 255), angle=-20), circle_mask(R_OUT))
paste_masked(img, linear((S, S), (95, 50, 15, 255), (225, 180, 105, 255), angle=-20), circle_mask(R_OUT - 14))
paste_masked(img, linear((S, S), (255, 226, 160, 255), (130, 78, 28, 255), angle=-20), circle_mask(R_OUT - 26))

# 3. Dark inner field (deep teal-navy, WoW UI feel)
paste_masked(img, radial((S, S), (36, 64, 92, 255), (8, 14, 26, 255), center=(C, C - 60), radius=R_RING, power=0.9),
             circle_mask(R_RING))
# subtle inner ring line
d = ImageDraw.Draw(img)
d.ellipse((C - R_RING + 8, C - R_RING + 8, C + R_RING - 8, C + R_RING - 8), outline=(200, 160, 90, 110), width=6)

# 4. Gold coin
CX, CY, R_COIN = C - 20, C + 10, 300
coin_shadow = Image.new("RGBA", (S, S))
ImageDraw.Draw(coin_shadow).ellipse((CX - R_COIN + 10, CY - R_COIN + 28, CX + R_COIN + 10, CY + R_COIN + 28), fill=(0, 0, 0, 160))
img.alpha_composite(coin_shadow.filter(ImageFilter.GaussianBlur(14)))
paste_masked(img, linear((S, S), (255, 236, 150, 255), (176, 106, 14, 255), angle=-25), circle_mask(R_COIN, CX, CY))
paste_masked(img, linear((S, S), (168, 98, 10, 255), (255, 228, 130, 255), angle=-25), circle_mask(R_COIN - 26, CX, CY))
paste_masked(img, radial((S, S), (255, 222, 110, 255), (214, 146, 30, 255), center=(CX - 70, CY - 90), radius=R_COIN, power=1.2),
             circle_mask(R_COIN - 40, CX, CY))
# milled edge dots
for k in range(48):
    a = 2 * math.pi * k / 48
    x, y = CX + math.cos(a) * (R_COIN - 13), CY + math.sin(a) * (R_COIN - 13)
    d.ellipse((x - 5, y - 5, x + 5, y + 5), fill=(255, 240, 180, 200))

# 5. Embossed quest "!" on the coin
ham = Image.new("RGBA", (S, S))
hd = ImageDraw.Draw(ham)
hd.polygon([(CX - 62, CY - 215), (CX + 62, CY - 215), (CX + 34, CY + 70), (CX - 34, CY + 70)], fill=(255, 255, 255, 255))
hd.ellipse((CX - 50, CY + 110, CX + 50, CY + 210), fill=(255, 255, 255, 255))
ham_mask = ham.split()[3]
# emboss: dark lower-right offset, light upper-left offset, body in deep gold
off_dark = ImageChops.offset(ham_mask, 9, 11)
off_light = ImageChops.offset(ham_mask, -7, -8)
paste_masked(img, Image.new("RGBA", (S, S), (110, 60, 5, 230)), off_dark)
paste_masked(img, Image.new("RGBA", (S, S), (255, 248, 200, 220)), off_light)
paste_masked(img, linear((S, S), (196, 124, 18, 255), (150, 86, 8, 255), angle=-25), ham_mask)

# 6. Shine on the coin
shine = Image.new("RGBA", (S, S))
ImageDraw.Draw(shine).ellipse((CX - 210, CY - 250, CX + 40, CY - 120), fill=(255, 255, 255, 90))
shine = shine.filter(ImageFilter.GaussianBlur(30))
paste_masked(img, shine, circle_mask(R_COIN - 40, CX, CY))

# 7. Green profit arrow badge, lower right
BX, BY, BR = C + 255, C + 250, 150
badge_sh = Image.new("RGBA", (S, S))
ImageDraw.Draw(badge_sh).ellipse((BX - BR + 6, BY - BR + 16, BX + BR + 6, BY + BR + 16), fill=(0, 0, 0, 170))
img.alpha_composite(badge_sh.filter(ImageFilter.GaussianBlur(12)))
paste_masked(img, linear((S, S), (255, 230, 160, 255), (120, 70, 20, 255), angle=-20), circle_mask(BR, BX, BY))
paste_masked(img, radial((S, S), (90, 220, 90, 255), (16, 110, 30, 255), center=(BX - 40, BY - 50), radius=BR, power=1.0),
             circle_mask(BR - 18, BX, BY))
pin = Image.new("RGBA", (S, S))
pd = ImageDraw.Draw(pin)
pd.ellipse((BX - 62, BY - 100, BX + 62, BY + 24), fill=(255, 255, 255, 255))
pd.polygon([(BX - 54, BY - 20), (BX + 54, BY - 20), (BX, BY + 98)], fill=(255, 255, 255, 255))
pd.ellipse((BX - 24, BY - 62, BX + 24, BY - 14), fill=(0, 0, 0, 0))
pm = pin.split()[3]
paste_masked(img, Image.new("RGBA", (S, S), (0, 60, 10, 200)), ImageChops.offset(pm, 5, 7))
paste_masked(img, Image.new("RGBA", (S, S), (250, 255, 240, 255)), pm)
# badge shine
bs = Image.new("RGBA", (S, S))
ImageDraw.Draw(bs).ellipse((BX - 110, BY - 130, BX + 20, BY - 60), fill=(255, 255, 255, 80))
paste_masked(img, bs.filter(ImageFilter.GaussianBlur(14)), circle_mask(BR - 18, BX, BY))

# 8. Sparkle on the coin's upper left
def sparkle(draw, x, y, r, w):
    draw.polygon([(x, y - r), (x + w, y - w), (x + r, y), (x + w, y + w), (x, y + r), (x - w, y + w), (x - r, y), (x - w, y - w)],
                 fill=(255, 255, 235, 255))
sp = Image.new("RGBA", (S, S))
sparkle(ImageDraw.Draw(sp), CX - 175, CY - 175, 70, 14)
img.alpha_composite(sp.filter(ImageFilter.GaussianBlur(2)))
sp2 = Image.new("RGBA", (S, S))
sparkle(ImageDraw.Draw(sp2), C - 300, C - 250, 34, 8)
img.alpha_composite(sp2.filter(ImageFilter.GaussianBlur(1)))

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)))
img.save(os.path.join(OUT, "Icon-1024.png"))
small = img.resize((128, 128), Image.LANCZOS)

# 32-bit uncompressed TGA with alpha, origin top-left
small.save(os.path.join(OUT, "..", "GoldQuests", "Media", "Icon.tga"), compression=None)

# preview sheet: dark UI background at the sizes the game uses
sheet = Image.new("RGBA", (128 + 64 + 32 + 20 + 120, 160), (24, 20, 16, 255))
x = 10
for sz in (128, 64, 32, 20):
    t = img.resize((sz, sz), Image.LANCZOS)
    sheet.alpha_composite(t, (x, 16 + (128 - sz) // 2))
    x += sz + 24
sheet = sheet.resize((sheet.width * 2, sheet.height * 2), Image.NEAREST)
sheet.save(os.path.join(OUT, "icon-preview.png"))
print("ok")
