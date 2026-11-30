"""Gera as texturas de detalhe do Sentinela Ômega (chefe da missão 3).

Saída em assets/sentinela/:
  painel_detalhe.png  camada de detalhe (multiplica a cor): frestas de painel
                      com cantos chanfrados, rebites, grelhas, escorridos de
                      óleo e arranhões. Repete sem emenda (1024 px).
  painel_normal.png   normal (padrão OpenGL) das mesmas frestas e rebites.
  estampa.png         decalque com transparência: número de série, olho do
                      Protocolo Vigia e faixa de aviso em diagonal.

Uso: python3 tools/gera_sentinela_texturas.py
"""
import math
import os
import random

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

S = 1024
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "sentinela")
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
rng = random.Random(7)


def split(x0, y0, x1, y1, depth, out):
    w, h = x1 - x0, y1 - y0
    if depth == 0 or (w <= 128 and h <= 128) or (depth < 3 and rng.random() < 0.12):
        out.append((x0, y0, x1, y1))
        return
    if w >= h:
        cut = x0 + 64 * rng.randint(1, max(1, w // 64 - 1))
        split(x0, y0, cut, y1, depth - 1, out)
        split(cut, y0, x1, y1, depth - 1, out)
    else:
        cut = y0 + 64 * rng.randint(1, max(1, h // 64 - 1))
        split(x0, y0, x1, cut, depth - 1, out)
        split(x0, cut, x1, y1, depth - 1, out)


def chamfer_poly(x0, y0, x1, y1, c):
    return [(x0 + c, y0), (x1 - c, y0), (x1, y0 + c), (x1, y1 - c),
            (x1 - c, y1), (x0 + c, y1), (x0, y1 - c), (x0, y0 + c)]


def wrap_draw(fn):
    """Desenha nas 9 cópias deslocadas para a textura repetir sem emenda."""
    for dx in (-S, 0, S):
        for dy in (-S, 0, S):
            fn(dx, dy)


def main():
    os.makedirs(OUT, exist_ok=True)
    panels = []
    split(0, 0, S, S, 6, panels)

    # Altura: 128 = superfície; frestas mais fundas, rebites salientes.
    height = Image.new("L", (S, S), 128)
    hd = ImageDraw.Draw(height)
    # Cor de detalhe (multiplica): quase branco, frestas e sujeira escuras.
    col = Image.new("L", (S, S), 246)
    cd = ImageDraw.Draw(col)

    for (x0, y0, x1, y1) in panels:
        c = min(18, (x1 - x0) // 6, (y1 - y0) // 6)
        # Leve variação de tom por painel (chapas trocadas em épocas diferentes).
        tone = rng.randint(232, 255)
        cd.polygon(chamfer_poly(x0 + 3, y0 + 3, x1 - 3, y1 - 3, c), fill=tone)
        hd.polygon(chamfer_poly(x0 + 3, y0 + 3, x1 - 3, y1 - 3, c), fill=rng.randint(132, 146))
        # Fresta: contorno chanfrado escuro e fundo.
        def seam(dx, dy, x0=x0, y0=y0, x1=x1, y1=y1, c=c):
            pts = chamfer_poly(x0 + 3 + dx, y0 + 3 + dy, x1 - 3 + dx, y1 - 3 + dy, c)
            cd.line(pts + [pts[0]], fill=120, width=4)
            hd.line(pts + [pts[0]], fill=40, width=5)
        wrap_draw(seam)
        w, h = x1 - x0, y1 - y0
        # Rebites ao longo das bordas dos painéis grandes.
        if w >= 128 and h >= 128 and rng.random() < 0.7:
            step = 32
            for x in range(x0 + 24, x1 - 20, step):
                for y in (y0 + 14, y1 - 14):
                    hd.ellipse((x - 4, y - 4, x + 4, y + 4), fill=215)
                    cd.ellipse((x - 4, y - 4, x + 4, y + 4), fill=200)
                    # Escorrido de ferrugem/óleo abaixo do rebite.
                    if rng.random() < 0.25:
                        L = rng.randint(20, 70)
                        for k in range(L):
                            a = int(40 * (1 - k / L))
                            cd.point((x + rng.randint(-1, 1), y + 5 + k), fill=max(0, 200 - a))
        # Grelha de ventilação em diagonal em alguns painéis médios.
        if 96 <= w <= 320 and 64 <= h <= 256 and rng.random() < 0.35:
            gx0, gy0 = x0 + w * 0.25, y0 + h * 0.3
            gx1, gy1 = x1 - w * 0.25, y1 - h * 0.3
            n = int((gx1 - gx0) // 12)
            for i in range(n):
                x = gx0 + i * 12
                hd.line((x, gy1, x + 10, gy0), fill=30, width=4)
                cd.line((x, gy1, x + 10, gy0), fill=70, width=3)
        # Painel de acesso com parafusos nos cantos.
        if 128 <= w <= 384 and 128 <= h <= 384 and rng.random() < 0.3:
            ax0, ay0 = x0 + 22, y0 + 22
            ax1, ay1 = ax0 + min(90, w - 44), ay0 + min(60, h - 44)
            pts = chamfer_poly(ax0, ay0, ax1, ay1, 8)
            hd.line(pts + [pts[0]], fill=70, width=3)
            cd.line(pts + [pts[0]], fill=150, width=2)
            for (bx, by) in ((ax0 + 7, ay0 + 7), (ax1 - 7, ay0 + 7), (ax0 + 7, ay1 - 7), (ax1 - 7, ay1 - 7)):
                hd.ellipse((bx - 3, by - 3, bx + 3, by + 3), fill=190)

    # Arranhões claros e sujeira em manchas.
    for _ in range(260):
        x, y = rng.uniform(0, S), rng.uniform(0, S)
        a = rng.uniform(0, math.pi)
        L = rng.uniform(8, 40)
        def scratch(dx, dy, x=x, y=y, a=a, L=L):
            cd.line((x + dx, y + dy, x + dx + math.cos(a) * L, y + dy + math.sin(a) * L), fill=255, width=1)
        wrap_draw(scratch)
    grime = Image.new("L", (S, S), 255)
    gd = ImageDraw.Draw(grime)
    for _ in range(90):
        x, y = rng.uniform(0, S), rng.uniform(0, S)
        r = rng.uniform(20, 90)
        v = rng.randint(200, 235)
        def blob(dx, dy, x=x, y=y, r=r, v=v):
            gd.ellipse((x - r + dx, y - r * 0.6 + dy, x + r + dx, y + r * 1.6 + dy), fill=v)
        wrap_draw(blob)
    grime = grime.filter(ImageFilter.GaussianBlur(22))
    col = ImageChops.multiply(col, grime)
    col_rgb = Image.merge("RGB", (col, col, col.point(lambda v: min(255, int(v * 1.02)))))
    col_rgb.save(os.path.join(OUT, "painel_detalhe.png"))

    # Normal a partir da altura (sobel), canal verde para cima (OpenGL).
    hgt = height.filter(ImageFilter.GaussianBlur(1.2))
    px = hgt.load()
    nimg = Image.new("RGB", (S, S))
    npx = nimg.load()
    k = 3.0
    for y in range(S):
        ym, yp = (y - 1) % S, (y + 1) % S
        for x in range(S):
            xm, xp = (x - 1) % S, (x + 1) % S
            dx = (px[xp, y] - px[xm, y]) / 255.0 * k
            dy = (px[x, yp] - px[x, ym]) / 255.0 * k
            nx, ny, nz = -dx, dy, 1.0
            l = math.sqrt(nx * nx + ny * ny + nz * nz)
            npx[x, y] = (int((nx / l * 0.5 + 0.5) * 255), int((ny / l * 0.5 + 0.5) * 255), int((nz / l * 0.5 + 0.5) * 255))
    nimg.save(os.path.join(OUT, "painel_normal.png"))

    # Decalque: número de série, olho do Protocolo e faixa de aviso.
    W, H = 1024, 512
    dec = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    dd = ImageDraw.Draw(dec)
    big = ImageFont.truetype(FONT, 190)
    small = ImageFont.truetype(FONT, 46)
    ink = (232, 228, 214, 235)
    dd.text((330, 70), "Ω-07", font=big, fill=ink)
    dd.text((336, 300), "PROTOCOLO VIGIA", font=small, fill=ink)
    dd.text((336, 360), "SENTINELA  CL. ÔMEGA", font=small, fill=(232, 228, 214, 170))
    # Olho dentro de um hexágono (emblema do Protocolo).
    cx, cy, r = 165, 230, 130
    hexa = [(cx + r * math.cos(math.radians(60 * i + 30)), cy + r * math.sin(math.radians(60 * i + 30))) for i in range(6)]
    dd.polygon(hexa, outline=ink, width=14)
    dd.ellipse((cx - 85, cy - 42, cx + 85, cy + 42), outline=ink, width=12)
    dd.ellipse((cx - 28, cy - 28, cx + 28, cy + 28), fill=(255, 48, 56, 240))
    # Faixa de aviso em diagonal embaixo.
    for i in range(-2, 22):
        x = i * 52
        color = (240, 196, 40, 235) if i % 2 == 0 else (24, 24, 26, 235)
        dd.polygon([(x, 512), (x + 52, 512), (x + 52 + 40, 440), (x + 40, 440)], fill=color)
    # Desgaste: pontinhos apagados no decalque.
    a = dec.split()[3]
    ad = ImageDraw.Draw(a)
    for _ in range(1600):
        x, y = rng.uniform(0, W), rng.uniform(0, H)
        rr = rng.uniform(1, 4)
        ad.ellipse((x - rr, y - rr, x + rr, y + rr), fill=0)
    dec.putalpha(a)
    dec.save(os.path.join(OUT, "estampa.png"))
    print("texturas do Sentinela em", os.path.abspath(OUT))


if __name__ == "__main__":
    main()
