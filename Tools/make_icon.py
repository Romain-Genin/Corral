# Génère l’icône de l’app (AppIcon.icns + aperçus PNG) dans le dossier donné.
# Usage : pip install pillow && python3 Tools/make_icon.py /chemin/du/dossier
import sys
from PIL import Image, ImageDraw, ImageFilter

S = 2048            # rendu en 2x puis réduction (anticrénelage)
k = S / 1024

def box(x0, y0, x1, y1):
    return [int(x0 * k), int(y0 * k), int(x1 * k), int(y1 * k)]

def rounded_mask(rect, radius):
    m = Image.new("L", (S, S), 0)
    ImageDraw.Draw(m).rounded_rectangle(rect, radius=int(radius * k), fill=255)
    return m

icon = Image.new("RGBA", (S, S), (0, 0, 0, 0))

# Ombre portée du corps de l'icône
body = box(100, 100, 924, 924)
shadow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
ImageDraw.Draw(shadow).rounded_rectangle(box(100, 116, 924, 940), radius=int(185 * k), fill=(10, 10, 40, 110))
shadow = shadow.filter(ImageFilter.GaussianBlur(28 * k))
icon.alpha_composite(shadow)

# Dégradé vertical indigo
top, bottom = (112, 128, 255), (68, 46, 205)
grad = Image.new("RGBA", (S, S))
gd = ImageDraw.Draw(grad)
for y in range(S):
    t = min(max((y - body[1]) / (body[3] - body[1]), 0), 1)
    c = tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3)) + (255,)
    gd.line([(0, y), (S, y)], fill=c)
icon.paste(grad, (0, 0), rounded_mask(body, 185))

layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
d = ImageDraw.Draw(layer)

# Grille 3 × 3
x0, y0, x1, y1 = 212, 212, 812, 812
gap = 34
n = 3
cell = (x1 - x0 - gap * (n - 1)) / n
def cell_rect(c, r, c2=None, r2=None):
    c2 = c if c2 is None else c2
    r2 = r if r2 is None else r2
    return (x0 + c * (cell + gap), y0 + r * (cell + gap),
            x0 + c2 * (cell + gap) + cell, y0 + r2 * (cell + gap) + cell)

for r in range(n):
    for c in range(n):
        if c < 2 and r < 2:
            continue
        d.rounded_rectangle(box(*cell_rect(c, r)), radius=int(34 * k),
                            fill=(255, 255, 255, 46), outline=(255, 255, 255, 90), width=int(5 * k))

# Sélection 2 × 2 « lassée »
sel = cell_rect(0, 0, 1, 1)
glow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
ImageDraw.Draw(glow).rounded_rectangle(box(*sel), radius=int(46 * k), fill=(255, 255, 255, 150))
glow = glow.filter(ImageFilter.GaussianBlur(26 * k))
icon.alpha_composite(glow)
d.rounded_rectangle(box(*sel), radius=int(46 * k), fill=(255, 255, 255, 250))

# Mini « fenêtre » dans la sélection : barre de titre avec trois points
bar_y = sel[1] + 70
for i, col in enumerate([(255, 95, 87), (254, 188, 46), (40, 200, 64)]):
    cx = sel[0] + 64 + i * 46
    d.ellipse(box(cx - 15, bar_y - 15, cx + 15, bar_y + 15), fill=col + (255,))
d.rounded_rectangle(box(sel[0] + 44, bar_y + 48, sel[2] - 44, bar_y + 60), radius=int(6 * k), fill=(90, 80, 220, 60))
for j, w in enumerate([0.72, 0.55, 0.64]):
    yy = bar_y + 110 + j * 62
    d.rounded_rectangle(box(sel[0] + 64, yy, sel[0] + 64 + (sel[2] - sel[0] - 128) * w, yy + 26),
                        radius=int(13 * k), fill=(90, 80, 220, 70))

icon.alpha_composite(layer)

# Pointeur de souris (noir bordé de blanc) au coin bas-droit de la sélection
px, py = sel[2] - 34, sel[3] - 34
arrow = [(0, 0), (0, 230), (58, 176), (100, 268), (142, 250), (100, 160), (176, 160)]
scale = 0.72
pts = [(px + x * scale, py + y * scale) for x, y in arrow]
ptr_shadow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
ImageDraw.Draw(ptr_shadow).polygon([(int((x + 4) * k), int((y + 12) * k)) for x, y in pts], fill=(10, 10, 40, 130))
ptr_shadow = ptr_shadow.filter(ImageFilter.GaussianBlur(9 * k))
icon.alpha_composite(ptr_shadow)
pd = ImageDraw.Draw(icon)
scaled = [(int(x * k), int(y * k)) for x, y in pts]
pd.polygon(scaled, fill=(24, 22, 48, 255))
pd.line(scaled + [scaled[0]], fill=(255, 255, 255, 255), width=int(13 * k), joint="curve")
for x, y in scaled:
    r = int(6.5 * k)
    pd.ellipse([x - r, y - r, x + r, y + r], fill=(255, 255, 255, 255))

final = icon.resize((1024, 1024), Image.LANCZOS)
out = sys.argv[1]
final.save(out + "/AppIcon-1024.png")
final.save(out + "/AppIcon.icns", sizes=[(16, 16), (32, 32), (64, 64), (128, 128), (256, 256), (512, 512), (1024, 1024)])
final.resize((256, 256), Image.LANCZOS).save(out + "/AppIcon-256.png")
print("ok")
