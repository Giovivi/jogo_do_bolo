"""Sons ambiente por local, feitos por síntese (sem amostras de terceiros).

Cada local tem:
  - uma "cama" longa (60 s) que dá a volta sem emenda audível;
  - vários sons soltos (pássaros, bipes, vapor...) que o jogo toca em
    intervalos, alturas, volumes e posições sorteados, para nunca repetir igual.
O preview (40 s) simula exatamente esse sorteio, para ouvir na prancha.

Uso: python3 ambiente.py <pasta_saida>
"""
import sys, os
import numpy as np
from synth import (SR, t_axis, noise, brown, pink, filt, env_exp, env_hump, osc, sweep,
                   svf_bandpass, mix, reverb, ping, fade, norm, loopable, thump, crackle, wind)
from scipy.io import wavfile

BED = 60.0


def smooth_rand(dur, rate, rng):
    x = filt(rng.standard_normal(int(dur * SR)), 'lp', rate, 1)
    return x / (np.abs(x).max() + 1e-9)


# ------------------------------------------------------------------ selva

def selva_cama(rng):
    d = BED
    gust = 0.5 + 0.5 * np.tanh(2 * smooth_rand(d, 0.15, rng))
    leaves = filt(pink(d, rng), 'bp', [1800, 7000], 2)
    # folhas = muitos estalinhos rápidos, densidade acompanha o vento
    rustle = crackle(d, 900, 2500, rng) * 0.25
    leaves = (leaves * 0.6 + rustle) * (0.25 + 0.75 * gust)
    air = filt(brown(d, rng), 'lp', 400) * (0.3 + 0.7 * gust) * 0.5
    # igarapé ao longe: bolhinhas
    water = np.zeros(int(d * SR))
    for p in rng.integers(0, len(water), int(d * 25)):
        L = int(0.03 * SR)
        f = rng.uniform(500, 1400)
        b = np.sin(2 * np.pi * np.cumsum(np.linspace(f, f * 1.6, L)) / SR) * np.exp(-np.arange(L) / (L / 4))
        water[p:p + L] += b[:len(water) - p] * rng.uniform(0.1, 0.4)
    water = filt(water, 'lp', 2500) * 0.25 + filt(pink(d, rng), 'bp', [300, 1200]) * 0.08
    # insetos bem baixos e com respiração própria
    ins_amp = 0.5 + 0.5 * smooth_rand(d, 0.05, rng)
    ins = svf_bandpass(noise(d, rng), 5200, 30) * (0.5 + 0.5 * np.sin(2 * np.pi * 38 * t_axis(d))) * ins_amp * 0.012
    return loopable(leaves * 0.8 + air + water + ins, 2.0)


def bird_trill(rng):
    n = rng.integers(4, 11)
    f = rng.uniform(2800, 4800)
    step = rng.uniform(0.045, 0.08)
    parts = []
    for i in range(n):
        d = step * rng.uniform(0.6, 0.85)
        fi = f * rng.uniform(0.97, 1.03)
        fr = sweep(fi * 1.15, fi * 0.85, d)
        parts.append((osc(fr, d) * env_hump(d, 0.3, 1.2), i * step, 1.0))
    return mix(*parts)


def bird_whistle(rng):
    # assobio de duas ou três notas (sabiá / bem-te-vi estilizado)
    notes = rng.integers(2, 4)
    parts = []
    t0 = 0
    base = rng.uniform(1800, 2800)
    for i in range(notes):
        d = rng.uniform(0.12, 0.35)
        f0 = base * rng.choice([1.0, 1.12, 1.26, 0.89])
        f1 = f0 * rng.uniform(0.9, 1.2)
        vib = 1 + 0.01 * np.sin(2 * np.pi * 22 * t_axis(d))
        s = osc(sweep(f0, f1, d) * vib, d) + 0.15 * osc(sweep(f0, f1, d) * 2 * vib, d)
        parts.append((s * env_hump(d, 0.2, 1.0), t0, 1.0))
        t0 += d + rng.uniform(0.04, 0.12)
    return mix(*parts)


def bird_chirps(rng):
    n = rng.integers(2, 5)
    parts = []
    for i in range(n):
        d = rng.uniform(0.04, 0.09)
        f = rng.uniform(3500, 6500)
        parts.append((osc(sweep(f, f * rng.uniform(0.5, 0.75), d), d) * env_hump(d, 0.15, 1.0), i * rng.uniform(0.1, 0.18), 1.0))
    return mix(*parts)


def bird_coo(rng):
    # pomba / juriti ao longe
    parts = []
    t0 = 0
    for i in range(rng.integers(2, 4)):
        d = rng.uniform(0.25, 0.45)
        f = rng.uniform(480, 560)
        s = osc(sweep(f, f * 0.92, d), d) + 0.3 * osc(sweep(f, f * 0.92, d) * 2, d)
        parts.append((filt(s, 'lp', 1500) * env_hump(d, 0.3, 1.0), t0, 1.0))
        t0 += d + rng.uniform(0.15, 0.3)
    return mix(*parts)


def folhas_rajada(rng):
    d = rng.uniform(1.5, 3.0)
    return filt(pink(d, rng), 'bp', [1500, 8000]) * env_hump(d, 0.4, 1.2) + crackle(d, 1500, 3000, rng) * 0.3 * env_hump(d, 0.4)


def galho(rng):
    d = 0.25
    return mix(*[(filt(noise(0.03, rng), 'bp', [800, 4000]) * env_exp(0.03, 0.006), rng.uniform(0, 0.15), rng.uniform(0.4, 1)) for _ in range(3)], dur=d)


# ------------------------------------------------------------------ escola (hub)

def escola_cama(rng):
    d = BED
    room = filt(brown(d, rng), 'lp', 180) * 0.6
    hvac = filt(pink(d, rng), 'bp', [200, 900]) * 0.18
    hum = (osc(60, d) * 0.03 + osc(120, d) * 0.05 + osc(180, d) * 0.01) * (0.8 + 0.2 * smooth_rand(d, 0.1, rng))
    fora = filt(pink(d, rng), 'bp', [1500, 5000]) * (0.4 + 0.6 * smooth_rand(d, 0.1, rng) ** 2) * 0.05
    return loopable(room + hvac + hum + fora, 2.0)


def passos_longe(rng):
    n = rng.integers(4, 9)
    step = rng.uniform(0.42, 0.55)
    parts = []
    for i in range(n):
        s = filt(noise(0.05, rng), 'bp', [300, 2500]) * env_exp(0.05, 0.01) + 0.0
        parts.append((s, i * step * rng.uniform(0.95, 1.05), rng.uniform(0.6, 1.0) * (0.4 + 0.6 * np.sin(np.pi * (i + 0.5) / n))))
    return reverb(mix(*parts), 1.2, 0.6, 3000, rng)


def porta_longe(rng):
    d = 0.6
    creak = svf_bandpass(noise(d, rng), sweep(rng.uniform(300, 500), rng.uniform(600, 900), d), 10) * env_hump(d, 0.5) * 0.4
    bang = thump(120, 60, 0.3, 0.06)
    return reverb(filt(mix((creak, 0, 1), (bang, d * 0.9, 0.8)), 'lp', 2500), 1.4, 0.6, 2500, rng)


def sino_escola(rng):
    f = rng.choice([523.25, 587.33])
    return reverb(mix(*[(ping(f * m, 2.0, 0.8, ((1, 1), (2.0, 0.4), (2.76, 0.2))), i * 0.6, 0.6) for i, m in enumerate([1.0, 0.84, 1.0])]), 2.0, 0.6, 3000, rng)


def lampada(rng):
    d = rng.uniform(0.5, 1.2)
    return filt(osc(120, d, 'square'), 'bp', [200, 3000]) * env_hump(d, 0.5, 0.5) * (0.5 + 0.5 * (rng.random(int(d * SR)) > 0.3))


def papel(rng):
    d = rng.uniform(0.3, 0.6)
    return crackle(d, 600, 2000, rng) * env_hump(d, 0.4)


# ------------------------------------------------------------------ base secreta

def base_cama(rng):
    d = BED
    drone = osc(48, d, 'saw') * 0.4 + osc(48.3, d, 'saw') * 0.4 + osc(96.2, d, 'tri') * 0.2
    drone = filt(drone, 'lp', 260) * (0.8 + 0.2 * smooth_rand(d, 0.08, rng))
    vent = filt(pink(d, rng), 'bp', [250, 1600]) * (0.6 + 0.4 * smooth_rand(d, 0.05, rng)) * 0.35
    servers = filt(noise(d, rng), 'bp', [3000, 6000]) * 0.03
    tone = osc(880, d) * 0.004 * (0.5 + 0.5 * smooth_rand(d, 0.03, rng))
    return loopable(drone * 0.7 + vent + servers + tone, 2.0)


def bipes(rng):
    n = rng.integers(2, 6)
    fs = rng.choice([1046.5, 1318.5, 1568.0, 2093.0], n)
    return mix(*[(ping(f, 0.12, 0.03), i * rng.uniform(0.09, 0.16), 1.0) for i, f in enumerate(fs)])


def vapor(rng):
    d = rng.uniform(0.8, 1.8)
    return filt(noise(d, rng), 'bp', [1800, 9000]) * env_hump(d, 0.1, 0.7)


def metal_longe(rng):
    f = rng.uniform(140, 320)
    hit = mix((ping(f, 1.6, 0.4, ((1, 1), (2.41, 0.6), (3.9, 0.4), (5.3, 0.2))), 0, 1), (filt(noise(0.03, rng), 'bp', [500, 3000]) * env_exp(0.03, 0.006), 0, 0.5))
    return reverb(filt(hit, 'lp', 2500), 1.8, 0.6, 2000, rng)


def radio(rng):
    d = rng.uniform(0.6, 1.4)
    t = t_axis(d)
    chatter = svf_bandpass(noise(d, rng), 900 + 500 * np.sin(2 * np.pi * rng.uniform(3, 6) * t), 6)
    gate = (filt(rng.standard_normal(len(t)), 'lp', 8) > 0).astype(float)
    gate = filt(gate, 'lp', 60)
    click = filt(noise(0.01, rng), 'hp', 2000)
    return mix((click, 0, 0.5), (filt(chatter * gate, 'bp', [400, 2800]), 0.02, 1.0), (click, d, 0.5))


def porta_pneumatica(rng):
    d = 0.7
    return reverb(mix((filt(noise(d, rng), 'bp', [1000, 6000]) * env_exp(d, 0.15), 0, 0.6), (thump(130, 60, 0.3, 0.06), d * 0.8, 0.8)), 1.2, 0.5, 2500, rng)


# ------------------------------------------------------------------ fábrica

def fabrica_cama(rng):
    d = BED
    t = t_axis(d)
    rumble = filt(brown(d, rng), 'lp', 140) * 0.9
    motor = filt(osc(37 * (1 + 0.01 * smooth_rand(d, 0.05, rng)), d, 'saw'), 'lp', 400) * 0.35
    # esteira: chacoalhar sem ritmo fixo (densidade variável)
    rattle = crackle(d, 250, 900, rng) * (0.5 + 0.5 * smooth_rand(d, 0.1, rng)) * 0.35
    air = filt(pink(d, rng), 'bp', [400, 2500]) * 0.15
    return loopable(rumble + motor + rattle + air, 2.0)


def prensa(rng):
    f = rng.uniform(55, 75)
    hit = mix((thump(f * 2, f * 0.6, 1.0, 0.18), 0, 1), (ping(rng.uniform(200, 300), 1.0, 0.3, ((1, 1), (2.3, 0.5), (4.1, 0.3))), 0, 0.3))
    hiss = filt(noise(0.6, rng), 'bp', [2000, 8000]) * env_exp(0.6, 0.18)
    return reverb(mix((hit, 0, 1), (hiss, 0.15, 0.4)), 2.0, 0.55, 1800, rng)


def corrente(rng):
    d = rng.uniform(0.8, 1.6)
    parts = [(ping(rng.uniform(1800, 3500), 0.12, 0.02, ((1, 1), (2.7, 0.5))), rng.uniform(0, d), rng.uniform(0.2, 0.6)) for _ in range(rng.integers(10, 25))]
    return reverb(mix(*parts, dur=d), 1.2, 0.4, 3000, rng)


def maquina_bip(rng):
    f = rng.choice([700, 820, 950])
    return mix(*[(osc(f, 0.18, 'square') * env_hump(0.18, 0.05, 0.3) * 0.4, i * 0.32, 1.0) for i in range(rng.integers(2, 4))])


# ------------------------------------------------------------------ tabela

AMB = {
    "selva": {
        "cama": selva_cama,
        "eventos": {
            # nome: (gerador, variações, intervalo_min, intervalo_max, volume_min, volume_max)
            "passaro_trinado": (bird_trill, 6, 4, 11, 0.25, 0.6),
            "passaro_assobio": (bird_whistle, 6, 6, 16, 0.25, 0.55),
            "passaro_pios": (bird_chirps, 6, 3, 9, 0.2, 0.45),
            "passaro_pomba": (bird_coo, 3, 14, 30, 0.2, 0.4),
            "folhas_rajada": (folhas_rajada, 4, 9, 20, 0.3, 0.6),
            "galho": (galho, 4, 10, 25, 0.2, 0.45),
        },
    },
    "escola": {
        "cama": escola_cama,
        "eventos": {
            "passos_longe": (passos_longe, 4, 10, 25, 0.25, 0.5),
            "porta_longe": (porta_longe, 3, 15, 35, 0.25, 0.45),
            "sino": (sino_escola, 2, 60, 120, 0.2, 0.35),
            "lampada": (lampada, 3, 20, 45, 0.15, 0.3),
            "papel": (papel, 3, 12, 30, 0.15, 0.3),
            "passaro_pios": (bird_chirps, 4, 15, 35, 0.06, 0.14),
        },
    },
    "base": {
        "cama": base_cama,
        "eventos": {
            "bipes": (bipes, 6, 5, 14, 0.15, 0.35),
            "vapor": (vapor, 4, 10, 25, 0.2, 0.45),
            "metal_longe": (metal_longe, 4, 12, 30, 0.15, 0.35),
            "radio": (radio, 4, 15, 35, 0.15, 0.3),
            "porta_pneumatica": (porta_pneumatica, 3, 18, 40, 0.2, 0.35),
        },
    },
    "fabrica": {
        "cama": fabrica_cama,
        "eventos": {
            "prensa": (prensa, 4, 5, 13, 0.3, 0.6),
            "vapor": (vapor, 4, 6, 16, 0.25, 0.5),
            "corrente": (corrente, 4, 9, 22, 0.2, 0.45),
            "metal_longe": (metal_longe, 4, 8, 20, 0.2, 0.45),
            "maquina_bip": (maquina_bip, 3, 14, 30, 0.12, 0.25),
        },
    },
}

BED_GAIN = {"selva": 0.55, "escola": 0.5, "base": 0.5, "fabrica": 0.55}


def save(path, x, peak=0.89):
    wavfile.write(path, SR, (norm(x, peak) * 32767).astype(np.int16))


def build(out):
    os.makedirs(out, exist_ok=True)
    for local, spec in AMB.items():
        rng = np.random.default_rng(sum(map(ord, local)))
        bed = spec["cama"](rng)
        save(os.path.join(out, f"amb_{local}_cama.wav"), bed, 0.7)
        events = {}
        for nome, (gen, nvar, *_rest) in spec["eventos"].items():
            events[nome] = []
            for v in range(nvar):
                r = np.random.default_rng(1000 + v * 37 + len(nome))
                x = fade(gen(r), 0.003, 0.05)
                events[nome].append(x)
                save(os.path.join(out, f"amb_{local}_{nome}_{v + 1}.wav"), x)
        # preview de 40 s: mesmo sorteio que o jogo fará
        P = 40.0
        n = int(P * SR)
        L = np.zeros(n)
        R = np.zeros(n)
        bn = norm(bed, 1.0) * BED_GAIN[local]
        start = int(np.random.default_rng(1).uniform(0, len(bn) - n))
        L += bn[start:start + n]
        R += np.roll(bn, 1500)[start:start + n]
        prng = np.random.default_rng(99)
        for nome, (gen, nvar, imin, imax, vmin, vmax) in spec["eventos"].items():
            tt = prng.uniform(0, imax * 0.6)
            while tt < P:
                x = norm(events[nome][prng.integers(0, nvar)], 1.0)
                # variação de altura: reamostra entre -2 e +2 semitons
                k = 2 ** (prng.uniform(-2, 2) / 12)
                idx = np.arange(0, len(x) - 1, k)
                x = np.interp(idx, np.arange(len(x)), x)
                g = prng.uniform(vmin, vmax)
                pan = prng.uniform(-0.8, 0.8)
                i = int(tt * SR)
                m = min(len(x), n - i)
                if m > 0:
                    L[i:i + m] += x[:m] * g * np.sqrt((1 - pan) / 2) * 1.2
                    R[i:i + m] += x[:m] * g * np.sqrt((1 + pan) / 2) * 1.2
                tt += prng.uniform(imin, imax)
        st = np.stack([L, R], 1)
        st[: int(1.5 * SR)] *= np.linspace(0, 1, int(1.5 * SR))[:, None]
        st[-int(2 * SR):] *= np.linspace(1, 0, int(2 * SR))[:, None]
        st = st / np.abs(st).max() * 0.85
        wavfile.write(os.path.join(out, f"preview_{local}.wav"), SR, (st * 32767).astype(np.int16))
        print(local, "ok")


if __name__ == "__main__":
    build(sys.argv[1])
