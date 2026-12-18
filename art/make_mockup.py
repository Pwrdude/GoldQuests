import math, random, sys
from PIL import Image, ImageDraw, ImageFont, ImageFilter
import os
HERE = os.path.dirname(os.path.abspath(__file__))
MEDIA = os.path.join(HERE, "..", "GoldQuests", "Media") + "/"
winter = sys.argv[1] == "winter"
K = 2
W, H = 640 * K, 590 * K
def tex(name, size=None):
    im = Image.open(MEDIA + name + ".tga").convert("RGBA")
    return im.resize(size, Image.LANCZOS) if size else im
SER = "/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf"
SANS = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
SANSB = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
def F(p, s): return ImageFont.truetype(p, s * K)
img = Image.new("RGBA", (W + 60 * K, H + 60 * K), (0, 0, 0, 0))
ox, oy = 30 * K, 40 * K
win = Image.new("RGBA", (W, H))
win.alpha_composite(tex("BackgroundWinter" if winter else "Background", (W - 8 * K, H - 8 * K)), (4 * K, 4 * K))
d = ImageDraw.Draw(win)
border = (215, 232, 255, 255) if winter else (255, 200, 80, 255)
d.rounded_rectangle((1, 1, W - 2, H - 2), radius=8 * K, outline=border, width=3 * K)
# snow
if winter:
    flake = tex("Snowflake")
    rnd = random.Random(5)
    for _ in range(34):
        s = rnd.randint(6, 14) * K
        fl = flake.resize((s, s), Image.LANCZOS)
        a = fl.split()[3].point(lambda v, f=0.25 + rnd.random() * 0.5: int(v * f))
        fl.putalpha(a)
        win.alpha_composite(fl, (rnd.randint(8, 620) * K, rnd.randint(10, 570) * K))
# banner
bx, by = (W - 540 * K) // 2 + 6 * K, 8 * K
win.alpha_composite(tex("BannerWinter" if winter else "Banner", (540 * K, 60 * K)), (bx, by))
d = ImageDraw.Draw(win)
tf = F(SER, 26)
t = "Gold Quests"
tw = d.textlength(t, font=tf)
cx = bx + 270 * K + 10 * K
for dx, dy in ((-2, 0), (2, 0), (0, -2), (0, 2), (2, 2)):
    d.text((cx - tw / 2 + dx, by + 6 * K + dy), t, font=tf, fill=(0, 0, 0, 255))
d.text((cx - tw / 2, by + 6 * K), t, font=tf, fill=(255, 247, 235, 255) if winter else (255, 214, 77, 255))
qf = F(SANS, 10)
q = "Greatfather Winter has a list. Yours is ranked by gold." if winter else "The best quests pay in gold. The rest pay in boar livers."
qw = d.textlength(q, font=qf)
d.text((cx - qw / 2, by + 38 * K), q, font=qf, fill=(255, 230, 166, 255))
icon = tex("Icon", (70 * K, 70 * K))
win.alpha_composite(icon, (bx + 8 * K - 35 * K, by + 29 * K - 35 * K))
sp = tex("Sparkle", (18 * K, 18 * K))
for x, y in ((bx - 50 * K, by - 2 * K), (bx + 26 * K, by + 2 * K), (cx + 120 * K, by + 4 * K), (cx - 150 * K, by + 6 * K)):
    win.alpha_composite(sp, (x, y))
if winter:
    win.alpha_composite(tex("Ribbon", (W - 20 * K, 6 * K)), (10 * K, 70 * K))
    holly = tex("Holly", (56 * K, 56 * K))
    win.alpha_composite(holly, (-14 * K, -16 * K))
    win.alpha_composite(holly.transpose(Image.FLIP_LEFT_RIGHT), (W - 42 * K, -16 * K))
d = ImageDraw.Draw(win)
# close button
d.rounded_rectangle((W - 30 * K, 8 * K, W - 10 * K, 28 * K), radius=4 * K, fill=(140, 20, 20, 255), outline=(230, 180, 80, 255), width=K)
d.text((W - 24 * K, 9 * K), "x", font=F(SANSB, 13), fill=(255, 220, 200, 255))
def btn(x, y, w, h, label, sel=False):
    d.rounded_rectangle((x, y, x + w, y + h), radius=4 * K, fill=(150, 18, 18, 255) if not sel else (190, 40, 30, 255),
                        outline=(230, 190, 90, 255) if sel else (100, 60, 30, 255), width=2 * K if sel else K)
    f = F(SANSB, 10)
    tw = d.textlength(label, font=f)
    d.text((x + (w - tw) / 2, y + (h - 12 * K) / 2), label, font=f, fill=(255, 210, 60, 255) if not sel else (255, 255, 255, 255))
# controls row
def check(x, y, label):
    d.rectangle((x, y + 2 * K, x + 20 * K, y + 22 * K), outline=(200, 160, 80, 255), width=K)
    d.line((x + 4 * K, y + 12 * K, x + 9 * K, y + 18 * K, x + 17 * K, y + 5 * K), fill=(255, 210, 60, 255), width=2 * K)
    d.text((x + 26 * K, y + 6 * K), label, font=F(SANS, 10), fill=(255, 210, 60, 255))
check(16 * K, 82 * K, "This zone only"); check(140 * K, 82 * K, "Hide too-high level"); check(290 * K, 82 * K, "Hide completed")
SET = len(sys.argv) > 2
btn(W - 116 * K, 82 * K, 100 * K, 24 * K, "Scan Zone")
btn(W - 222 * K, 82 * K, 100 * K, 24 * K, "Back to List" if SET else "Settings", SET)
d.rectangle((12 * K, 112 * K, W - 12 * K, 132 * K), fill=(0, 0, 0, 115))
d.line((12 * K, 132 * K, W - 12 * K, 132 * K), fill=(255, 200, 76, 180), width=K)
hf = F(SANSB, 10)
d.text((16 * K, 116 * K), "Rank", font=hf, fill=(255, 210, 60, 255))
d.text((62 * K, 116 * K), "Quest  /  where to find it", font=hf, fill=(255, 210, 60, 255))
t = "Gold paid v"; d.text((W - 26 * K - d.textlength(t, font=hf), 116 * K), t, font=hf, fill=(255, 210, 60, 255))
rowsd = [
    ("The Sunken Ledger [24]", "Pick up: Harbormaster Doyle - Westfall  56.2, 31.4", "4g 75s"),
    ("Bounty: Gnoll Warlord [22]", "Turn in: Marshal Hale - Redridge Mountains  30.1, 44.7", "3g 20s"),
    ("Crates for the Coast [21]", "Pick up: Quartermaster Reed - Duskwood  73.9, 46.0", "2g 85s"),
    ("Lost Shipment [20]", "Pick up: Foreman Tilda - Loch Modan  35.5, 48.2", "1g 90s"),
    ("Spider Silk Run [19]", "Next step: Duskwood  44.8, 70.3", "1g 45s"),
    ("A Letter to Lakeshire [18]", "Pick up: Courier Benn - Elwynn Forest  41.7, 65.5", "1g 10s"),
    ("Wolf Pelts for Winter [18]", "Pick up: Tanner Orla - Westfall  52.4, 53.0", "95s"),
    ("Kobold Candles [17]", "Pick up: Miner Fenn - Elwynn Forest  39.5, 80.2", "72s"),
    ("Murloc Menace [16]", "Location not recorded yet", "60s"),
]
glow_col = {1: (255, 199, 51), 2: (204, 217, 242), 3: (217, 128, 64)}
glow = tex("Glow", (W - 20 * K, 40 * K))
nf, wf, gf = F(SANS, 11), F(SANS, 9), F(SANSB, 11)
for i, r in enumerate(rowsd):
    y = 136 * K + i * 32 * K
    d.rectangle((16 * K, y, W - 16 * K, y + 32 * K), fill=(0, 0, 0, 90 if i % 2 else 50))
    if i < 3:
        g = glow.copy(); c = glow_col[i + 1]; px = g.load()
        for yy in range(g.height):
            for xx2 in range(g.width):
                px[xx2, yy] = (c[0], c[1], c[2], int(px[xx2, yy][3] * 0.32))
        win.alpha_composite(g, (10 * K, y - 4 * K))
        win.alpha_composite(tex("Medal%d" % (i + 1), (26 * K, 26 * K)), (22 * K, y + 3 * K))
        d = ImageDraw.Draw(win)
    else:
        t = "#%d" % (i + 1); f2 = F(SANSB, 12)
        d.text((16 * K + 20 * K - d.textlength(t, font=f2) / 2, y + 8 * K), t, font=f2, fill=(255, 210, 60, 255))
    name, lvl = r[0].rsplit(" ", 1)
    d.text((62 * K, y + 3 * K), name, font=nf, fill=(255, 255, 255, 255))
    d.text((62 * K + d.textlength(name + " ", font=nf), y + 3 * K), lvl, font=nf, fill=(150, 150, 150, 255))
    if i == 4:
        d.text((62 * K + d.textlength(r[0] + "  ", font=nf), y + 3 * K), "(in log)", font=nf, fill=(255, 255, 102, 255))
    if not r[1].startswith("Location"):
        k, rest = r[1].split(":", 1)
        d.text((62 * K, y + 18 * K), k + ":", font=wf, fill=(128, 255, 128, 255))
        d.text((62 * K + d.textlength(k + ": ", font=wf), y + 18 * K), rest.strip(), font=wf, fill=(205, 205, 205, 255))
    else:
        d.text((62 * K, y + 18 * K), r[1], font=wf, fill=(255, 128, 64, 255))
    gw = d.textlength(r[2], font=gf)
    coin = tex("Coin", (12 * K, 12 * K))
    d.text((W - 42 * K - gw, y + 9 * K), r[2], font=gf, fill=(255, 215, 0, 255))
    win.alpha_composite(coin, (int(W - 38 * K), y + 10 * K)); d = ImageDraw.Draw(win)
d.text((W - 90 * K, 492 * K), "9 quests", font=F(SANS, 9), fill=(128, 128, 128, 255))
if SET:
    ov = Image.new("RGBA", (W - 24 * K, H - 112 * K - 68 * K), (8, 13, 20, 250))
    win.alpha_composite(ov, (12 * K, 112 * K))
    d = ImageDraw.Draw(win)
    d.line((12 * K, 112 * K, W - 12 * K, 112 * K), fill=(255, 200, 76, 180), width=K)
    X0, Y0 = 12 * K, 112 * K
    d.text((X0 + 20 * K, Y0 + 10 * K), "Gold Quests Settings", font=F(SER, 20), fill=(255, 214, 77, 255))
    def sec(t, y):
        d.text((X0 + 20 * K, Y0 + y * K), t, font=F(SANSB, 11), fill=(255, 210, 60, 255))
        d.line((X0 + 20 * K, Y0 + (y + 17) * K, X0 + 580 * K, Y0 + (y + 17) * K), fill=(255, 200, 76, 150), width=K)
    def ck(t, y, on=True):
        x, yy = X0 + 26 * K, Y0 + y * K
        d.rectangle((x, yy + 2 * K, x + 20 * K, yy + 22 * K), outline=(200, 160, 80, 255), width=K)
        if on: d.line((x + 4 * K, yy + 12 * K, x + 9 * K, yy + 18 * K, x + 17 * K, yy + 5 * K), fill=(255, 210, 60, 255), width=2 * K)
        d.text((x + 28 * K, yy + 5 * K), t, font=F(SANS, 11), fill=(255, 255, 255, 255))
    def stp(t, y, v):
        d.text((X0 + 30 * K, Y0 + (y + 5) * K), t, font=F(SANS, 11), fill=(255, 255, 255, 255))
        btn(X0 + 388 * K, Y0 + (y + 2) * K, 28 * K, 22 * K, "-")
        vf = F(SANSB, 14); d.text((X0 + 440 * K - d.textlength(v, font=vf) / 2, Y0 + (y + 4) * K), v, font=vf, fill=(255, 210, 60, 255))
        btn(X0 + 464 * K, Y0 + (y + 2) * K, 28 * K, 22 * K, "+")
    sec("Look and sound", 52)
    d.text((X0 + 30 * K, Y0 + 80 * K), "Winter Veil look", font=F(SANS, 11), fill=(255, 255, 255, 255))
    for i, (t, sel) in enumerate((("Auto", True), ("Always on", False), ("Off", False))):
        btn(X0 + (160 + i * 100) * K, Y0 + 74 * K, 96 * K, 22 * K, t, sel)
    ck("Falling snow (during Winter Veil)", 104); ck("Sounds (coins, map pings, record paydays)", 130); ck("Show minimap button", 156)
    sec("Quest list", 196)
    ck("Hide quests this character already completed", 220); ck("Hide quests too far above my level", 246)
    stp("Levels above me that still count", 274, "3")
    sec("Waypoints", 314)
    stp("Quests to send to TomTom at once", 340, "15")
    btn(X0 + 26 * K, Y0 + 374 * K, 190 * K, 24 * K, "Clear Recorded Quests...")
# trophy bar
ty = H - 64 * K
d.rectangle((12 * K, ty, W - 12 * K, ty + 20 * K), fill=(0, 0, 0, 115))
d.line((12 * K, ty, W - 12 * K, ty), fill=(255, 200, 76, 180), width=K)
win.alpha_composite(tex("Coin", (14 * K, 14 * K)), (18 * K, ty + 3 * K))
d = ImageDraw.Draw(win)
tfnt = F(SANSB, 9)
segs = [("Quest gold earned ", (255, 210, 60)), ("38g 40s", (255, 215, 0)), ("   ·   ", (138, 106, 58)),
        ("Turn-ins: 57", (255, 210, 60)), ("   ·   ", (138, 106, 58)),
        ("Best payday: The Sunken Ledger ", (255, 210, 60)), ("4g 75s", (255, 215, 0))]
x = 38 * K
for t, c in segs:
    d.text((x, ty + 4 * K), t, font=tfnt, fill=c); x += d.textlength(t, font=tfnt)
d.text((16 * K, H - 28 * K), "9 ranked / 41 recorded", font=F(SANS, 10), fill=(255, 255, 255, 255))
btn(W - 130 * K, H - 36 * K, 116 * K, 24 * K, "Clear Waypoints")
btn(W - 252 * K, H - 36 * K, 116 * K, 24 * K, "Copy /way List")
btn(W - 408 * K, H - 36 * K, 150 * K, 24 * K, "Send All to TomTom", True)
# window shadow
sh = Image.new("RGBA", img.size)
ImageDraw.Draw(sh).rounded_rectangle((ox + 6 * K, oy + 10 * K, ox + W + 6 * K, oy + H + 10 * K), radius=12 * K, fill=(0, 0, 0, 180))
img.alpha_composite(sh.filter(ImageFilter.GaussianBlur(10 * K)))
img.alpha_composite(win, (ox, oy))
bg = Image.new("RGBA", img.size, (58, 72, 60, 255) if winter else (70, 62, 48, 255))
bg.alpha_composite(img)
out = os.path.join(HERE, "screens", ("settings" if SET else ("winter-veil" if winter else "gold-rush")) + ".png")
bg.convert("RGB").save(out)
print(out)
