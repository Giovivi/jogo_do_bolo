# Gera as texturas de folhagem da selva (RGBA). Usa folhas do ambientCG (CC0)
# para os galhos e a hera; monstera, bananeira e samambaia são desenhadas aqui.
import math, random, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageEnhance
# Uso: python3 gera_folhas_selva.py <saida> <pasta ambientCG com LeafSet024, LeafSet029 e Foliage001 em 1K-PNG>
TEX = sys.argv[2]
OUT = sys.argv[1]
random.seed(7)

def load_leaves(aid, grid):
    col = Image.open(f'{TEX}/{aid}/{aid}_1K-PNG_Color.png').convert('RGB')
    op = Image.open(f'{TEX}/{aid}/{aid}_1K-PNG_Opacity.png').convert('L')
    rgba = col.copy(); rgba.putalpha(op)
    W = col.width // grid
    out = []
    for j in range(grid):
        for i in range(grid):
            c = rgba.crop((i*W, j*W, (i+1)*W, (j+1)*W))
            bb = c.getchannel('A').point(lambda v: 255 if v > 40 else 0).getbbox()
            if bb: out.append(c.crop(bb))
    return out

def tint(im, r, g, b, bright=1.0):
    a = np.asarray(im).astype(np.float32)
    a[..., 0] *= r * bright; a[..., 1] *= g * bright; a[..., 2] *= b * bright
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), 'RGBA')

def bezier(p0, p1, p2, n=60):
    return [((1-t)**2*p0[0]+2*(1-t)*t*p1[0]+t*t*p2[0], (1-t)**2*p0[1]+2*(1-t)*t*p1[1]+t*t*p2[1]) for t in [k/(n-1) for k in range(n)]]

def stroke(d, pts, w0, w1, col):
    for k in range(len(pts)-1):
        w = w0 + (w1-w0)*k/(len(pts)-1)
        d.line([pts[k], pts[k+1]], fill=col, width=max(1, int(w)))
        d.ellipse([pts[k][0]-w/2, pts[k][1]-w/2, pts[k][0]+w/2, pts[k][1]+w/2], fill=col)

def paste_rot(base, leaf, pos, ang, scale):
    l = leaf.resize((max(2, int(leaf.width*scale)), max(2, int(leaf.height*scale))), Image.LANCZOS)
    # a folha do atlas aponta para cima: pecíolo embaixo
    l = l.rotate(ang, expand=True, resample=Image.BICUBIC)
    base.alpha_composite(l, (int(pos[0]-l.width/2), int(pos[1]-l.height/2)))

S = 2  # supersample

# ---------------------------------------------------------------- galho da copa
def galho():
    leaves = load_leaves('LeafSet024', 3)
    N = 1024*S
    im = Image.new('RGBA', (N, N), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    bark = (70, 52, 36, 255)
    main = bezier((N*0.5, N*0.98), (N*0.42, N*0.55), (N*0.55, N*0.08))
    stroke(d, main, 26*S, 6*S, bark)
    twigs = []
    for k in range(9):
        t = 0.15 + 0.09*k
        p = main[int(t*(len(main)-1))]
        side = -1 if k % 2 else 1
        end = (p[0] + side*random.uniform(0.25, 0.4)*N, p[1] - random.uniform(0.05, 0.2)*N)
        mid = ((p[0]+end[0])/2, min(p[1], end[1]) - 0.03*N)
        tw = bezier(p, mid, end, 30)
        stroke(d, tw, 10*S, 3*S, bark)
        twigs.append(tw)
    twigs.append(main)
    for tw in twigs:
        for k in range(5, len(tw), 4):
            p = tw[k]
            q = tw[k-1]
            ang = math.degrees(math.atan2(-(p[1]-q[1]), p[0]-q[0])) - 90
            for side in (-1, 1):
                lf = random.choice(leaves)
                g = random.uniform(0.7, 1.0)
                lf = tint(lf, 0.62*g, 0.9*g, 0.5*g, random.uniform(0.75, 1.1))
                paste_rot(im, lf, (p[0]+side*random.uniform(20, 50)*S, p[1]-random.uniform(0, 30)*S), ang + side*random.uniform(35, 70), random.uniform(0.36, 0.5)*S)
        lf = tint(random.choice(leaves), 0.6, 0.92, 0.48)
        p, q = tw[-1], tw[-3]
        paste_rot(im, lf, p, math.degrees(math.atan2(-(p[1]-q[1]), p[0]-q[0])) - 90, 0.55*S)
    return im.resize((1024, 1024), Image.LANCZOS)

# ---------------------------------------------------------------- monstera
def leaf_shading(mask, base, vein_img, light=(0.0, 1.0)):
    h, w = mask.shape
    yy, xx = np.mgrid[0:h, 0:w] / max(h, w)
    n = np.asarray(Image.effect_noise((w, h), 60).filter(ImageFilter.GaussianBlur(6))).astype(np.float32)/255.0
    col = np.zeros((h, w, 3), np.float32)
    for c in range(3):
        col[..., c] = base[c] * (0.85 + 0.3*n)
    v = np.asarray(vein_img).astype(np.float32)/255.0
    col = col*(1-0.45*v[..., None]) + np.array([0.55, 0.72, 0.35])[None, None]*0.45*v[..., None]
    return col

def monstera():
    N = 1024*S
    m = Image.new('L', (N, N), 0)
    d = ImageDraw.Draw(m)
    cx = N*0.5
    base_y, tip_y = N*0.80, N*0.04
    def half(t):
        # t=0 base, 1 ponta; lobos basais abaixo da base
        return 0.44*N*(math.sin(math.pi*(0.18+0.82*t))**0.75)*(1-0.15*t)
    pts = []
    for k in range(121):
        t = k/120
        pts.append((cx + half(t), base_y - (base_y-tip_y)*t))
    for k in range(120, -1, -1):
        t = k/120
        pts.append((cx - half(t), base_y - (base_y-tip_y)*t))
    d.polygon(pts, fill=255)
    # lobos basais (coração)
    for side in (-1, 1):
        d.ellipse([cx + side*0.17*N - 0.17*N, base_y - 0.2*N, cx + side*0.17*N + 0.17*N, base_y + 0.1*N], fill=255)
    d.polygon([(cx, base_y - 0.02*N), (cx - 0.035*N, base_y + 0.16*N), (cx + 0.035*N, base_y + 0.16*N)], fill=0)
    veins = Image.new('L', (N, N), 0)
    dv = ImageDraw.Draw(veins)
    stroke(dv, [(cx, base_y + 0.02*N), (cx, tip_y + 0.02*N)], 16*S, 5*S, 255)
    rnd = random.Random(3)
    for side in (-1, 1):
        for k in range(8):
            t = 0.04 + k*0.115
            y0 = base_y - (base_y-tip_y)*t
            ang = math.radians(62 - k*3)
            L = 0.6*N
            vend = (cx + side*math.sin(ang)*L, y0 - math.cos(ang)*L*1.1)
            vmid = (cx + side*math.sin(ang)*L*0.5, y0 - math.cos(ang)*L*0.4)
            stroke(dv, bezier((cx, y0), vmid, vend, 30), 7*S, 3*S, 190)
            if k >= 7:
                continue
            # fenda entre esta nervura e a próxima: da borda para dentro, afinando
            t2 = t + 0.057
            y1 = base_y - (base_y-tip_y)*t2
            depth = rnd.uniform(0.45, 0.8)
            a2 = math.radians(60 - k*3)
            sl = []
            for j in range(21):
                u = j/20
                r = (0.1 + 0.4*u)*N
                p = (cx + side*math.sin(a2)*r, y1 - math.cos(a2)*r*0.9 - 0.03*N*u*u)
                sl.append(p)
            inner = int(len(sl)*(1-depth))
            for j in range(inner, len(sl)-1):
                w = (10 + 34*(j-inner)/(len(sl)-inner))*S
                d.line([sl[j], sl[j+1]], fill=0, width=int(w))
            if k in (1, 2, 3, 4, 5) and rnd.random() < 0.85:
                r = 0.13*N
                hp = (cx + side*math.sin(a2)*r, y1 - math.cos(a2)*r)
                hw, hh = rnd.uniform(9, 14)*S, rnd.uniform(22, 34)*S
                hole = Image.new('L', (int(hw*2+4), int(hh*2+4)), 0)
                ImageDraw.Draw(hole).ellipse([2, 2, hw*2+2, hh*2+2], fill=255)
                hole = hole.rotate(-side*math.degrees(a2)+side*90, expand=True)
                m.paste(0, (int(hp[0]-hole.width/2), int(hp[1]-hole.height/2)), hole)
    mask = np.asarray(m.resize((1024, 1024), Image.LANCZOS)).astype(np.float32)/255
    vein = veins.resize((1024, 1024), Image.LANCZOS).filter(ImageFilter.GaussianBlur(1.2))
    col = leaf_shading(mask, (0.07, 0.26, 0.08), vein)
    edge = np.asarray(Image.fromarray((mask*255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(22))).astype(np.float32)/255
    col *= (0.65 + 0.4*edge)[..., None]
    out = np.dstack([np.clip(col*255, 0, 255), mask*255]).astype(np.uint8)
    return Image.fromarray(out, 'RGBA')

# ---------------------------------------------------------------- bananeira
def bananeira():
    W, H = 512*S, 1024*S
    m = Image.new('L', (W, H), 0)
    d = ImageDraw.Draw(m)
    pts = []
    for k in range(101):
        t = k/100
        w = 0.46*W*math.sin(math.pi*min(1, t*1.05))**0.6 * (1-0.25*t)
        pts.append((W/2 + w, H*(0.97 - 0.94*t)))
    for k in range(100, -1, -1):
        t = k/100
        w = 0.46*W*math.sin(math.pi*min(1, t*1.05))**0.6 * (1-0.25*t)
        pts.append((W/2 - w, H*(0.97 - 0.94*t)))
    d.polygon(pts, fill=255)
    veins = Image.new('L', (W, H), 0)
    dv = ImageDraw.Draw(veins)
    dv.line([(W/2, H*0.97), (W/2, H*0.03)], fill=255, width=12*S)
    for k in range(70):
        y = H*(0.94 - k*0.0128)
        for side in (-1, 1):
            dv.line([(W/2, y), (W/2 + side*0.5*W, y - 0.12*H)], fill=90, width=2*S)
    # rasgos ao longo das nervuras
    for k in range(9):
        y = H*random.uniform(0.12, 0.85)
        side = random.choice((-1, 1))
        x0 = W/2 + side*random.uniform(0.12, 0.25)*W
        d.line([(x0, y), (W/2 + side*0.55*W, y - 0.13*H*(0.55*W-abs(x0-W/2))/(0.5*W))], fill=0, width=4*S)
    mask = np.asarray(m.resize((512, 1024), Image.LANCZOS)).astype(np.float32)/255
    vein = veins.resize((512, 1024), Image.LANCZOS)
    col = leaf_shading(mask, (0.18, 0.42, 0.12), vein)
    yy, xx = np.mgrid[0:1024, 0:512]
    edgefade = np.clip(np.abs(xx-256)/256, 0, 1)
    col = col*(1-0.35*edgefade[..., None]**3) + np.array([0.45, 0.42, 0.15])*0.35*edgefade[..., None]**3
    out = np.dstack([np.clip(col*255, 0, 255), mask*255]).astype(np.uint8)
    return Image.fromarray(out, 'RGBA')

# ---------------------------------------------------------------- samambaia
def samambaia():
    W, H = 512*S, 1024*S
    im = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    rnd = random.Random(5)
    rach = bezier((W*0.5, H*0.99), (W*0.44, H*0.45), (W*0.53, H*0.02), 160)
    for k in range(6, len(rach)-3, 3):
        t = k/len(rach)
        p = rach[k]
        L = 0.46*W*(math.sin(math.pi*min(1.0, 0.12+t*0.95))**0.9)
        for side in (-1, 1):
            g = rnd.uniform(0.78, 1.08)
            col = (int(52*g), int(112*g), int(34*g), 255)
            ang = math.radians(68 - 18*t)
            tip = (p[0] + side*math.sin(ang)*L, p[1] - math.cos(ang)*L)
            nx, ny = -math.cos(ang)*side, -math.sin(ang)
            wbase = 11*S*(1-0.5*t)
            poly_a, poly_b = [], []
            n = 12
            for j in range(n+1):
                u = j/n
                cxp = p[0] + (tip[0]-p[0])*u
                cyp = p[1] + (tip[1]-p[1])*u - 6*S*math.sin(math.pi*u)
                w = wbase*(1-u**1.6)*(1.0 + 0.35*(j % 2))
                poly_a.append((cxp + nx*w, cyp + ny*w*0.4 - w*0.5))
                poly_b.append((cxp - nx*w, cyp - ny*w*0.4 + w*0.5))
            d.polygon(poly_a + poly_b[::-1], fill=col)
            d.line([p, tip], fill=(int(70*g), int(140*g), int(50*g), 255), width=2*S)
    stroke(d, rach, 9*S, 2*S, (64, 88, 32, 255))
    return im.resize((512, 1024), Image.LANCZOS)

# ---------------------------------------------------------------- hera (cipó com folhas)
def hera():
    leaves = load_leaves('LeafSet029', 3)
    W, H = 384*S, 1024*S
    im = Image.new('RGBA', (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    pts = [(W/2 + math.sin(y/H*9)*W*0.12, y) for y in np.linspace(0, H, 100)]
    stroke(d, pts, 7*S, 7*S, (72, 60, 38, 255))
    for k in range(3, len(pts), 4):
        p = pts[k]
        side = 1 if (k//4) % 2 else -1
        lf = tint(random.choice(leaves[:7]), 0.55, 0.85, 0.5, random.uniform(0.7, 1.0))
        paste_rot(im, lf, (p[0]+side*38*S, p[1]+12*S), 180 + side*random.uniform(30, 60), random.uniform(0.28, 0.36)*S)
    return im.resize((384, 1024), Image.LANCZOS)

def capim():
    c = Image.open(f'{TEX}/Foliage001/Foliage001_1K-PNG_Color.png').convert('RGB')
    o = Image.open(f'{TEX}/Foliage001/Foliage001_1K-PNG_Opacity.png').convert('L')
    c.putalpha(o)
    return c.resize((512, 512), Image.LANCZOS)

for name, fn in [('copa_galho', galho), ('monstera', monstera), ('bananeira', bananeira), ('samambaia', samambaia), ('hera', hera), ('capim', capim)]:
    im = fn()
    # sangra a cor por baixo do alfa (evita contorno escuro no mipmap)
    a = np.asarray(im).astype(np.float32)
    rgb = a[..., :3]; al = a[..., 3:]/255
    blur = np.asarray(Image.fromarray(np.clip(rgb*al, 0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(12))).astype(np.float32)
    wb = np.asarray(Image.fromarray((al[..., 0]*255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(12))).astype(np.float32)[..., None]/255
    fill = blur/np.maximum(wb, 1e-3)
    rgb = rgb*al + fill*(1-al)
    Image.fromarray(np.dstack([np.clip(rgb, 0, 255), a[..., 3]]).astype(np.uint8), 'RGBA').save(f'{OUT}/{name}.png')
    print(name, im.size)
