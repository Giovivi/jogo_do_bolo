"""Gera todos os efeitos sonoros e ambientes do jogo por síntese (numpy/scipy).

Tudo é feito do zero aqui: não há amostras de terceiros, então não há crédito
a dar (domínio público / CC0 por construção).

Uso: python3 synth.py <pasta_saida>   -> grava .wav (44,1 kHz, mono)
"""
import sys, os
import numpy as np
from scipy import signal
from scipy.io import wavfile

SR = 44100
RNG = np.random.default_rng(7)


# ------------------------------------------------------------------ básico

def t_axis(dur):
    return np.arange(int(dur * SR)) / SR


def noise(dur, rng=RNG):
    return rng.standard_normal(int(dur * SR))


def brown(dur, rng=RNG):
    x = np.cumsum(rng.standard_normal(int(dur * SR)))
    x = signal.sosfilt(signal.butter(1, 20, 'hp', fs=SR, output='sos'), x)
    return x / (np.abs(x).max() + 1e-9)


def pink(dur, rng=RNG):
    n = int(dur * SR)
    X = np.fft.rfft(rng.standard_normal(n))
    f = np.fft.rfftfreq(n, 1 / SR)
    f[0] = 1
    X /= np.sqrt(f)
    x = np.fft.irfft(X, n)
    return x / (np.abs(x).max() + 1e-9)


def filt(x, kind, f, order=2):
    return signal.sosfilt(signal.butter(order, f, kind, fs=SR, output='sos'), x)


def env_exp(n_or_dur, decay, attack=0.002):
    n = n_or_dur if isinstance(n_or_dur, int) else int(n_or_dur * SR)
    t = np.arange(n) / SR
    e = np.exp(-t / decay)
    a = int(attack * SR)
    if a > 0:
        e[:a] *= np.linspace(0, 1, a)
    return e


def env_hump(dur, peak=0.4, sharp=2.0):
    """Sobe e desce (whoosh). peak = posição relativa do máximo."""
    t = np.linspace(0, 1, int(dur * SR))
    up = np.clip(t / peak, 0, 1) ** sharp
    down = np.clip((1 - t) / (1 - peak), 0, 1) ** sharp
    return np.minimum(up, down)


def osc(freq, dur, shape='sine'):
    n = int(dur * SR)
    f = np.broadcast_to(np.asarray(freq, float), (n,)) if np.ndim(freq) else np.full(n, float(freq))
    ph = 2 * np.pi * np.cumsum(f) / SR
    if shape == 'sine':
        return np.sin(ph)
    if shape == 'saw':
        return 2 * ((ph / (2 * np.pi)) % 1) - 1
    if shape == 'square':
        return np.sign(np.sin(ph))
    if shape == 'tri':
        return 2 * np.abs(2 * ((ph / (2 * np.pi)) % 1) - 1) - 1


def sweep(f0, f1, dur, curve='exp'):
    t = np.linspace(0, 1, int(dur * SR))
    if curve == 'exp':
        return f0 * (f1 / f0) ** t
    return f0 + (f1 - f0) * t


def svf_bandpass(x, fc, q=2.0):
    """Passa-banda com frequência variável no tempo (state variable filter)."""
    fc = np.broadcast_to(np.asarray(fc, float), x.shape)
    g = np.tan(np.pi * np.clip(fc, 20, SR * 0.45) / SR)
    k = 1.0 / q
    out = np.empty_like(x)
    ic1 = ic2 = 0.0
    a1 = 1 / (1 + g * (g + k))
    for i in range(len(x)):
        gi = g[i]
        a1i = a1[i]
        v3 = x[i] - ic2
        v1 = a1i * ic1 + gi * a1i * v3
        v2 = ic2 + gi * v1
        ic1 = 2 * v1 - ic1
        ic2 = 2 * v2 - ic2
        out[i] = v1
    return out


def svf_lowpass(x, fc, q=0.7):
    fc = np.broadcast_to(np.asarray(fc, float), x.shape)
    g = np.tan(np.pi * np.clip(fc, 20, SR * 0.45) / SR)
    k = 1.0 / q
    out = np.empty_like(x)
    ic1 = ic2 = 0.0
    a1 = 1 / (1 + g * (g + k))
    for i in range(len(x)):
        gi = g[i]
        a1i = a1[i]
        v3 = x[i] - ic2
        v1 = a1i * ic1 + gi * a1i * v3
        v2 = ic2 + gi * v1
        ic1 = 2 * v1 - ic1
        ic2 = 2 * v2 - ic2
        out[i] = v2
    return out


def pad(x, dur):
    n = int(dur * SR)
    if len(x) >= n:
        return x[:n]
    return np.concatenate([x, np.zeros(n - len(x))])


def mix(*parts, dur=None):
    """parts = (sinal, início_s, ganho)."""
    end = max(int(s * SR) + len(x) for x, s, g in parts)
    if dur:
        end = max(end, int(dur * SR))
    out = np.zeros(end)
    for x, s, g in parts:
        i = int(s * SR)
        out[i:i + len(x)] += x * g
    return out


def reverb(x, size=0.6, wet=0.25, bright=4000, rng=None):
    rng = rng or np.random.default_rng(3)
    ir = rng.standard_normal(int(size * SR)) * np.exp(-np.arange(int(size * SR)) / (size * SR / 5))
    ir = filt(ir, 'lp', bright)
    ir /= np.sqrt(np.sum(ir ** 2))
    wet_sig = signal.fftconvolve(x, ir)
    dry = np.concatenate([x, np.zeros(len(wet_sig) - len(x))])
    return dry * (1 - wet * 0.5) + wet_sig * wet


def drive(x, amount=2.0):
    return np.tanh(x * amount) / np.tanh(amount)


def crackle(dur, rate=60, bright=3000, rng=RNG):
    """Estalos de fogo: impulsos curtos aleatórios filtrados."""
    n = int(dur * SR)
    x = np.zeros(n)
    k = rng.poisson(rate * dur)
    for p in rng.integers(0, n, k):
        L = int(rng.uniform(0.0008, 0.004) * SR)
        burst = rng.standard_normal(L) * np.exp(-np.arange(L) / (L / 4)) * rng.uniform(0.2, 1)
        x[p:p + L] += burst[:max(0, min(L, n - p))]
    return filt(x, 'hp', bright, 2)


def fire_bed(dur, rng=RNG):
    b = brown(dur, rng)
    lfo = 0.6 + 0.4 * filt(rng.standard_normal(int(dur * SR)), 'lp', 6)
    lfo = lfo / (np.abs(lfo).max() + 1e-9)
    roar = filt(b, 'lp', 900) * (0.6 + 0.4 * lfo)
    hiss = filt(noise(dur, rng), 'bp', [1500, 5000]) * 0.15
    return roar + hiss + crackle(dur, 90, 2500, rng) * 0.8


def whoosh(dur, f0, f1, f2=None, q=1.8, peak=0.45, rng=RNG):
    n = noise(dur, rng)
    if f2 is None:
        fc = sweep(f0, f1, dur)
    else:
        h = int(len(n) * peak)
        fc = np.concatenate([sweep(f0, f1, h / SR), sweep(f1, f2, (len(n) - h) / SR)])[:len(n)]
        fc = pad(fc, dur)
        fc[fc == 0] = f2
    return svf_bandpass(n, fc, q) * env_hump(dur, peak)


def thump(f0, f1, dur, decay):
    return osc(sweep(f0, f1, dur), dur) * env_exp(dur, decay, 0.001)


def ping(freq, dur, decay, partials=((1, 1),)):
    t = t_axis(dur)
    x = sum(a * np.sin(2 * np.pi * freq * m * t) * np.exp(-t / (decay / m ** 0.5)) for m, a in partials)
    a = min(len(x), int(0.002 * SR))
    x[:a] *= np.linspace(0, 1, a)
    return x


def fade(x, a=0.005, b=0.02):
    x = x.copy()
    na, nb = int(a * SR), int(b * SR)
    if na:
        x[:na] *= np.linspace(0, 1, na)
    if nb:
        x[-nb:] *= np.linspace(1, 0, nb)
    return x


def norm(x, peak=0.89):
    x = x - np.mean(x)
    return x / (np.abs(x).max() + 1e-9) * peak


def trim(x, thresh=1e-4):
    idx = np.where(np.abs(x) > thresh * np.abs(x).max())[0]
    return x[:idx[-1] + 1] if len(idx) else x


# ------------------------------------------------------------------ comum

def s_impacto_leve():
    body = thump(160, 60, 0.18, 0.045)
    smack = filt(noise(0.05), 'bp', [700, 3500]) * env_exp(0.05, 0.008)
    click = filt(noise(0.006), 'hp', 3000) * env_exp(0.006, 0.0015)
    return mix((body, 0, 1.0), (smack, 0, 0.7), (click, 0, 0.4))


def s_impacto_forte():
    body = drive(thump(130, 42, 0.45, 0.11), 2.5)
    crunch = drive(filt(noise(0.12), 'bp', [300, 2500]) * env_exp(0.12, 0.025), 3)
    click = filt(noise(0.01), 'hp', 2500) * env_exp(0.01, 0.002)
    x = mix((body, 0, 1.0), (crunch, 0, 0.6), (click, 0, 0.5))
    return reverb(x, 0.5, 0.18, 2500)


def s_dash():
    w = whoosh(0.32, 300, 2200, 700, q=1.6, peak=0.35)
    return fade(w)


def s_pulo():
    w = whoosh(0.18, 400, 1400, q=1.4, peak=0.3)
    step = filt(noise(0.04), 'lp', 900) * env_exp(0.04, 0.01)
    return mix((step, 0, 0.6), (w, 0.01, 0.6))


def s_heroi_ferido():
    body = thump(220, 90, 0.2, 0.05)
    grunt = filt(osc(sweep(180, 120, 0.18), 0.18, 'saw'), 'bp', [300, 1400]) * env_hump(0.18, 0.15, 1.2)
    hit = filt(noise(0.05), 'bp', [800, 4000]) * env_exp(0.05, 0.01)
    return mix((body, 0, 0.8), (hit, 0, 0.5), (grunt, 0.01, 0.35))


def s_heroi_caido():
    fall = osc(sweep(440, 110, 0.7), 0.7, 'tri') * env_exp(0.7, 0.3)
    fall = filt(fall, 'lp', 2000)
    thud = thump(110, 40, 0.4, 0.1)
    return reverb(mix((fall, 0, 0.5), (thud, 0.55, 1.0)), 0.8, 0.25)


def s_reviver():
    notes = [523.25, 659.25, 783.99, 1046.5]
    parts = [(ping(f, 0.9, 0.35, ((1, 1), (2, 0.3), (3, 0.12))), i * 0.08, 0.5) for i, f in enumerate(notes)]
    shimmer = filt(noise(1.0), 'bp', [5000, 9000]) * env_hump(1.0, 0.4) * 0.08
    return reverb(mix(*parts, (shimmer, 0, 1)), 1.0, 0.35, 6000)


# ------------------------------------------------------------------ Fênix

def s_garra_a():
    sl = filt(noise(0.16), 'hp', 2500) * env_exp(0.16, 0.035, 0.004)
    w = whoosh(0.2, 600, 3000, 900, q=2.2, peak=0.3)
    fire = fire_bed(0.35) * env_exp(0.35, 0.09, 0.01)
    return fade(mix((w, 0, 0.7), (sl, 0.03, 0.55), (fire, 0.02, 0.45)))


def s_garra_b():
    w = whoosh(0.18, 900, 4000, 1500, q=3.0, peak=0.25)
    ring = ping(2400, 0.4, 0.09, ((1, 1), (1.47, 0.6), (2.09, 0.4))) * 0.25
    fire = crackle(0.3, 140, 3500) * env_exp(0.3, 0.08)
    puff = filt(brown(0.3), 'lp', 1200) * env_hump(0.3, 0.2)
    return fade(mix((w, 0, 0.7), (ring, 0.04, 0.6), (fire, 0.03, 0.7), (puff, 0, 0.5)))


def s_asas_fogo():
    d = 1.4
    bed = fire_bed(d) * env_hump(d, 0.3, 1.2)
    flap = whoosh(0.5, 200, 900, 250, q=1.2, peak=0.4)
    flap2 = whoosh(0.5, 220, 1000, 300, q=1.2, peak=0.4, rng=np.random.default_rng(11))
    roar = filt(brown(d), 'lp', 300) * env_hump(d, 0.25)
    return fade(reverb(mix((bed, 0, 0.8), (roar, 0, 0.8), (flap, 0, 0.7), (flap2, 0.35, 0.6)), 0.7, 0.2))


def s_chama_azul():
    d = 1.3
    chord = [392.0, 587.33, 783.99, 1174.66]
    pad_ = sum(ping(f, d, 0.7, ((1, 1), (2, 0.25))) for f in chord) * env_hump(d, 0.25, 1.0)
    rise = osc(sweep(300, 1200, d), d) * env_hump(d, 0.6) * 0.15
    breath = filt(noise(d), 'bp', [1200, 4000]) * env_hump(d, 0.3) * 0.25
    sparkle = sum(ping(RNG.uniform(2500, 6000), 0.3, 0.06) for _ in range(1)) * 0
    tw = mix(*[(ping(RNG.uniform(2500, 5500), 0.25, 0.05), RNG.uniform(0.1, 0.9), 0.12) for _ in range(14)], dur=d)
    return fade(reverb(mix((pad_, 0, 0.35), (rise, 0, 1), (breath, 0, 1), (tw[:int(d * SR)], 0, 1)), 1.0, 0.35, 7000))


def bird_cry(dur=0.7, f0=1400, f1=2400, f2=900):
    h = int(dur * SR * 0.35)
    f = np.concatenate([sweep(f0, f1, h / SR), sweep(f1, f2, dur - h / SR)])
    f = pad(f, dur)
    f[f == 0] = f2
    vib = 1 + 0.035 * np.sin(2 * np.pi * 28 * t_axis(dur))
    s = osc(f * vib, dur, 'saw')
    s = svf_bandpass(s, f * 1.5, 3) + 0.3 * svf_bandpass(s, f * 3, 4)
    return s * env_hump(dur, 0.2, 1.0)


def explosion(dur=1.6, low=60, bright=1800, rng=RNG):
    # Sem o "tum" grave no fim (pedido da Vivi): corpo da explosão sem graves.
    sub = np.zeros(int(dur * SR))
    body = filt(noise(dur, rng), 'bp', [700, max(bright, 1500) * 2]) * env_exp(dur, dur * 0.12, 0.002)
    crack = filt(noise(0.15, rng), 'hp', 1500) * env_exp(0.15, 0.03)
    deb = crackle(dur, 50, 2000, rng) * env_exp(dur, dur * 0.3)
    return filt(drive(mix((sub, 0, 1.0), (body, 0, 0.8), (crack, 0, 0.8), (deb, 0.05, 0.7)), 1.8), 'hp', 500)


def s_mergulho_a():
    cry = bird_cry(0.75)
    fall = whoosh(0.7, 300, 2600, q=2.0, peak=0.9)
    boom = mix((explosion(1.8), 0, 1), (fire_bed(1.8) * env_exp(1.8, 0.6), 0, 0.6))
    return fade(reverb(mix((cry, 0, 0.55), (fall, 0.5, 0.8), (boom, 1.2, 1.0)), 1.1, 0.25))


def s_mergulho_b():
    rise = fire_bed(0.9) * env_hump(0.9, 0.9, 1.5)
    fall = whoosh(0.55, 500, 3200, q=2.5, peak=0.95)
    boom = explosion(2.0, 50, 2200)
    tail = fire_bed(2.0) * env_exp(2.0, 0.9)
    return fade(reverb(mix((rise, 0, 0.6), (fall, 0.35, 0.9), (boom, 0.9, 1.1), (tail, 0.95, 0.6)), 1.3, 0.28))


def s_forma_golpe():
    w = whoosh(0.3, 250, 2000, 500, q=1.5, peak=0.35)
    fire = fire_bed(0.5) * env_exp(0.5, 0.15, 0.01)
    low = thump(120, 70, 0.3, 0.08)
    return fade(mix((w, 0, 0.8), (fire, 0.02, 0.7)))


def s_penas():
    d = 1.3
    parts = []
    for i in range(9):
        r = np.random.default_rng(100 + i)
        f = r.uniform(1500, 3500)
        parts.append((whoosh(0.12, f, f * 2.2, q=3, peak=0.3, rng=r), 0.05 + i * 0.11 + r.uniform(0, 0.04), r.uniform(0.35, 0.6)))
        parts.append((crackle(0.15, 200, 3000, r) * env_exp(0.15, 0.04), 0.12 + i * 0.11, 0.4))
    bed = fire_bed(d) * env_hump(d, 0.4) * 0.3
    return fade(reverb(mix((bed, 0, 1), *parts, dur=d), 0.6, 0.2))


def s_investida():
    d = 0.8
    jet = fire_bed(d) * env_hump(d, 0.3, 1.0)
    w = whoosh(d, 200, 1800, 400, q=1.2, peak=0.3)
    low = filt(brown(d), 'lp', 200) * env_hump(d, 0.3)
    return fade(mix((jet, 0, 0.8), (w, 0, 0.9), (low, 0, 0.8)))


def s_transformacao():
    d = 1.6
    cry = bird_cry(1.0, 1100, 2100, 700)
    flame = fire_bed(d) * env_hump(d, 0.5, 1.0)
    swell = osc(sweep(80, 160, d), d, 'saw')
    swell = filt(swell, 'lp', 700) * env_hump(d, 0.7)
    return fade(reverb(mix((flame, 0, 0.8), (swell, 0, 0.4), (cry, 0.4, 0.5)), 1.2, 0.3))


# ------------------------------------------------------------------ Feixe

def s_disparo_a():
    d = 0.2
    f = sweep(2600, 420, d)
    tone = osc(f, d, 'square') * 0.4 + osc(f * 1.005, d, 'saw') * 0.4
    tone = svf_lowpass(tone, f * 3) * env_exp(d, 0.07, 0.001)
    hiss = filt(noise(d), 'hp', 4000) * env_exp(d, 0.02)
    return fade(mix((tone, 0, 0.9), (hiss, 0, 0.25)))


def s_disparo_b():
    d = 0.25
    t = t_axis(d)
    car = sweep(1600, 600, d)
    mod = np.sin(2 * np.pi * np.cumsum(car * 2.01) / SR) * 3 * np.exp(-t / 0.05)
    tone = np.sin(2 * np.pi * np.cumsum(car) / SR + mod) * env_exp(d, 0.08, 0.001)
    body = thump(240, 90, d, 0.04)
    zap = filt(noise(0.03), 'bp', [2000, 8000]) * env_exp(0.03, 0.006)
    return fade(mix((tone, 0, 0.8), (body, 0, 0.5), (zap, 0, 0.5)))


def s_disparo_forte():
    d = 0.55
    charge = osc(sweep(400, 1800, 0.12), 0.12, 'saw') * np.linspace(0, 1, int(0.12 * SR)) ** 2
    # Sem grave no fim (pedido da Vivi): a varredura para em 700 Hz.
    f = sweep(2600, 700, d)
    tone = osc(f, d, 'saw') + osc(f * 1.5, d, 'square') * 0.3
    tone = filt(svf_lowpass(tone, f * 2.5), 'hp', 450) * env_exp(d, 0.14, 0.001)
    boom = thump(160, 45, d, 0.12)
    sz = filt(noise(0.08), 'hp', 3000) * env_exp(0.08, 0.015)
    return filt(fade(reverb(mix((filt(charge, 'lp', 4000), 0, 0.3), (tone, 0.1, 0.8), (sz, 0.1, 0.5)), 0.6, 0.2)), 'hp', 400)


def loopable(x, xf=0.25):
    """Cruza o fim com o começo para o loop não estalar."""
    n = int(xf * SR)
    head = x[:n]
    tail = x[-n:]
    w = np.linspace(0, 1, n)
    body = x[n:-n].copy()
    joined = tail * (1 - w) + head * w
    return np.concatenate([body, joined])


def s_laser_loop():
    d = 2.6
    t = t_axis(d)
    base = 110
    hum = osc(base, d, 'saw') * 0.5 + osc(base * 2.003, d, 'saw') * 0.3 + osc(base * 3.01, d, 'square') * 0.1
    flutter = 1 + 0.25 * np.sin(2 * np.pi * 7 * t) * np.sin(2 * np.pi * 0.77 * t)
    hum = filt(hum, 'lp', 1800) * flutter
    buzz = svf_bandpass(noise(d), 2200 + 600 * np.sin(2 * np.pi * 0.77 * t), 4) * 0.5
    sizz = crackle(d, 120, 5000) * 0.4
    return loopable(mix((hum, 0, 0.8), (buzz, 0, 1), (sizz, 0, 1)))


def s_ruptura():
    d = 0.7
    parts = []
    for i, f0 in enumerate([1800, 2100, 2500]):
        f = sweep(f0, 300, d)
        parts.append((svf_lowpass(osc(f, d, 'saw'), f * 3) * env_exp(d, 0.18, 0.003), i * 0.025, 0.35))
    w = whoosh(d, 500, 4000, 800, q=1.4, peak=0.25)
    boom = thump(140, 50, 0.4, 0.08)
    return fade(reverb(mix(*parts, (w, 0, 0.7)), 0.6, 0.2))


def s_aniquilacao_a():
    c = 1.1
    charge = osc(sweep(150, 1400, c), c, 'saw') + osc(sweep(152, 1410, c), c, 'saw')
    charge = filt(charge, 'lp', 3000) * np.linspace(0, 1, int(c * SR)) ** 1.5
    d = 1.5
    t = t_axis(d)
    beam = osc(85, d, 'saw') + osc(170.5, d, 'saw') * 0.6 + osc(341, d, 'square') * 0.2
    beam = filt(beam, 'lp', 2500) * (1 + 0.3 * np.sin(2 * np.pi * 9 * t))
    beam = beam + svf_bandpass(noise(d), sweep(800, 3000, d), 3) * 1.2
    beam *= env_exp(d, 0.9, 0.005) * np.clip((d - t) / 0.2, 0, 1)
    boom = explosion(1.2, 50, 1500)
    # Sem a subida de carga no começo (pedido da Vivi): começa direto no raio.
    return fade(reverb(mix((boom, 0, 0.8), (drive(beam, 1.8), 0, 0.6)), 1.2, 0.3), 0.003)


def s_aniquilacao_b():
    c = 0.6
    charge = svf_bandpass(noise(c), sweep(300, 6000, c), 6) * np.linspace(0, 1, int(c * SR)) ** 2
    d = 1.3
    t = t_axis(d)
    f = 300 + 200 * np.sin(2 * np.pi * 1.2 * t)
    beam = osc(f, d, 'saw') + osc(f * 1.5, d, 'saw') * 0.5
    beam = svf_lowpass(beam, 1500 + 1000 * np.sin(2 * np.pi * 1.2 * t)) * env_exp(d, 0.8, 0.003)
    beam *= np.clip((d - t) / 0.25, 0, 1)
    boom = thump(120, 35, 0.8, 0.25)
    return fade(reverb(mix((charge, 0, 0.6), (drive(beam, 2), c, 0.6)), 1.0, 0.3))


# ------------------------------------------------------------------ Mistral

def lightning(dur=0.35, rng=RNG, bright=1500):
    n = int(dur * SR)
    x = np.zeros(n)
    # rajada de estalos que vai rareando
    pos = 0
    while pos < n:
        L = int(rng.uniform(0.0005, 0.003) * SR)
        x[pos:pos + L] += rng.standard_normal(min(L, n - pos)) * rng.uniform(0.4, 1)
        pos += int(rng.exponential(0.004 + pos / n * 0.03) * SR) + 1
    x = filt(x, 'hp', bright)
    return x * env_exp(n, dur * 0.35, 0.0005)


def s_descarga_a():
    crack = lightning(0.35)
    snap = filt(noise(0.02), 'hp', 2000) * env_exp(0.02, 0.004)
    rumble = filt(brown(0.9), 'lp', 250) * env_exp(0.9, 0.25, 0.02)
    return fade(reverb(mix((snap, 0, 0.8), (crack, 0, 0.9), (rumble, 0.03, 0.7)), 0.7, 0.2))


def s_descarga_b():
    d = 0.4
    t = t_axis(d)
    buzz = osc(60 + 40 * np.sin(2 * np.pi * 30 * t), d, 'square')
    buzz = filt(buzz, 'bp', [150, 4000]) * env_exp(d, 0.12, 0.001)
    crack = lightning(0.3, np.random.default_rng(21), 2500)
    zap = osc(sweep(3000, 800, 0.1), 0.1) * env_exp(0.1, 0.03)
    return fade(mix((buzz, 0, 0.45), (crack, 0, 0.9), (zap, 0, 0.3)))


def wind(dur, center=600, spread=400, q=1.5, rate=0.25, rng=RNG, whistle=0.0):
    t = t_axis(dur)
    lfo = filt(rng.standard_normal(len(t)), 'lp', rate * 2)
    lfo = lfo / (np.abs(lfo).max() + 1e-9)
    fc = center + spread * lfo
    x = svf_bandpass(pink(dur, rng), fc, q)
    amp = 0.6 + 0.4 * filt(rng.standard_normal(len(t)), 'lp', rate * 3) / 0.02
    amp = 0.55 + 0.45 * np.tanh(amp)
    x *= amp
    if whistle:
        x += svf_bandpass(noise(dur, rng), fc * 2.5, 25) * whistle * amp
    return x


def s_furacao_loop():
    d = 3.2
    w = wind(d, 700, 350, 1.4, 0.6, np.random.default_rng(5), whistle=0.35)
    low = filt(brown(d, np.random.default_rng(6)), 'lp', 220) * 0.6
    zaps = mix(*[(lightning(0.12, np.random.default_rng(30 + i), 3000), 0.3 + i * 0.9, 0.25) for i in range(3)], dur=d)[:int(d * SR)]
    return loopable(mix((w, 0, 1.0), (low, 0, 1), (zaps, 0, 1)), 0.4)


def s_vendaval():
    d = 0.9
    g = whoosh(d, 250, 1600, 350, q=1.0, peak=0.3)
    g2 = whoosh(d, 500, 2600, 700, q=2.5, peak=0.32, rng=np.random.default_rng(9))
    low = filt(brown(d), 'lp', 180) * env_hump(d, 0.3)
    return fade(mix((g, 0, 1), (g2, 0.02, 0.5), (low, 0, 0.6)))


def s_geada_a():
    d = 2.6
    gust = wind(d, 900, 500, 1.2, 0.8, np.random.default_rng(12), whistle=0.5) * env_hump(d, 0.35, 1.2)
    tw = []
    r = np.random.default_rng(13)
    for i in range(40):
        tw.append((ping(r.uniform(2200, 7000), 0.4, r.uniform(0.04, 0.12), ((1, 1), (2.76, 0.3))), r.uniform(0.3, 2.0), r.uniform(0.05, 0.18)))
    # Sem o tambor grave no finalzinho (pedido da Vivi): só o estalo do gelo.
    crack = filt(noise(0.4), "bp", [1200, 6000]) * env_exp(0.4, 0.06)
    shatter = mix(*[(filt(noise(0.05, r), 'hp', 3000) * env_exp(0.05, 0.01), 2.0 + r.uniform(0, 0.25), r.uniform(0.2, 0.5)) for _ in range(12)])
    return fade(reverb(mix((gust, 0, 0.8), *tw, (crack, 1.95, 0.5), (shatter, 0, 0.6), dur=d), 1.4, 0.35, 7000))


def s_geada_b():
    d = 2.8
    thunder = filt(brown(2.0, np.random.default_rng(14)), 'lp', 400) * env_exp(2.0, 0.6, 0.05)
    crack = lightning(0.5, np.random.default_rng(15), 1200)
    freeze = osc(sweep(2000, 6000, 1.2), 1.2) * env_hump(1.2, 0.8) * 0.15
    ice = svf_bandpass(noise(1.4), sweep(1500, 7000, 1.4), 8) * env_hump(1.4, 0.85)
    boom = thump(80, 30, 1.0, 0.3)
    r = np.random.default_rng(16)
    tw = [(ping(r.uniform(3000, 8000), 0.3, 0.05), 1.5 + r.uniform(0, 1.0), 0.1) for _ in range(25)]
    return fade(reverb(mix((crack, 0, 0.9), (thunder, 0, 1.0), (freeze, 0.4, 1), (ice, 0.3, 0.5), *tw, dur=d), 1.5, 0.35, 6000))


# ------------------------------------------------------------------ inimigos

def s_inimigo_carga():
    d = 0.6
    f = sweep(300, 1600, d)
    x = osc(f, d, 'tri') + osc(f * 1.01, d, 'saw') * 0.3
    return fade(filt(x, 'lp', 3000) * np.linspace(0.1, 1, int(d * SR)) ** 1.5)


def s_inimigo_tiro():
    d = 0.22
    f = sweep(1100, 180, d)
    x = svf_lowpass(osc(f, d, 'square'), f * 4) * env_exp(d, 0.08, 0.001)
    body = thump(200, 70, 0.15, 0.04)
    return fade(mix((x, 0, 0.7), (body, 0, 0.6)))


def s_drone_tiro():
    d = 0.14
    f = sweep(2200, 700, d)
    x = osc(f, d, 'sine') + osc(f * 2, d, 'square') * 0.2
    return fade(x * env_exp(d, 0.05, 0.001))


def s_inimigo_morre():
    d = 0.8
    down = osc(sweep(800, 60, d), d, 'saw')
    down = svf_lowpass(down, sweep(3000, 200, d)) * env_exp(d, 0.35)
    thud = thump(120, 45, 0.4, 0.1)
    return fade(mix((down, 0, 0.6), (filt(thud, 'hp', 200), 0.3, 0.5)))


def s_explosao():
    return fade(reverb(explosion(1.4), 0.9, 0.25))


def s_chefe_pisao():
    d = 1.6
    sub = drive(thump(70, 28, d, 0.4), 2)
    rumble = filt(brown(d), 'lp', 300) * env_exp(d, 0.45, 0.005)
    metal = ping(180, 1.0, 0.25, ((1, 1), (2.3, 0.5), (3.9, 0.3))) * 0.25
    deb = crackle(1.0, 40, 1500) * env_exp(1.0, 0.3)
    return fade(reverb(mix((sub, 0, 1), (rumble, 0, 0.8), (metal, 0, 1), (deb, 0.05, 0.5)), 1.2, 0.3, 2000))


def s_chefe_laser():
    d = 1.6
    t = t_axis(d)
    beam = osc(55, d, 'saw') + osc(110.4, d, 'saw') * 0.7 + osc(221, d, 'square') * 0.2
    beam = filt(beam, 'lp', 1200) * (1 + 0.3 * np.sin(2 * np.pi * 12 * t))
    beam = beam + svf_bandpass(noise(d), 1500, 2) * 0.6
    e = np.clip(t / 0.25, 0, 1) * np.clip((d - t) / 0.3, 0, 1)
    return fade(drive(beam * e, 2))


def s_chefe_punho():
    d = 0.9
    # Sem o tum (pedido da Vivi): jato e batida metálica aguda, nada grave.
    jet = filt(noise(d), 'bp', [900, 4000]) * env_hump(d, 0.2)
    w = whoosh(d, 600, 2600, 900, q=1.2, peak=0.5)
    clang = ping(1250, 0.5, 0.1, ((1, 1), (1.53, 0.7), (2.41, 0.5), (3.7, 0.3)))
    crunch = filt(noise(0.06), 'hp', 2000) * env_exp(0.06, 0.012)
    return filt(fade(reverb(mix((jet, 0, 0.6), (w, 0, 0.6), (clang, 0.55, 0.6), (crunch, 0.55, 0.7)), 0.6, 0.15, 6000)), 'hp', 450)


def s_missil():
    d = 0.8
    whistle = osc(sweep(2400, 900, d), d) * env_hump(d, 0.7) * 0.4
    hiss = filt(noise(d), 'bp', [800, 4000]) * env_hump(d, 0.8) * 0.5
    boom = explosion(1.3, 55, 1600)
    return fade(reverb(mix((whistle, 0, 1), (hiss, 0, 1), (boom, d, 1.0)), 1.0, 0.25))


def s_alarme_chefe():
    d = 1.6
    t = t_axis(d)
    f = 500 + 300 * (np.sin(2 * np.pi * 1.25 * t) > 0)
    x = filt(osc(f, d, 'square'), 'lp', 2200) * 0.5
    return fade(reverb(x, 0.8, 0.3))


# ------------------------------------------------------------------ interface / mundo

def s_ui_clique():
    a = ping(1200, 0.08, 0.02) + 0.4 * ping(2400, 0.08, 0.01)
    return fade(a, 0.001, 0.01)


def s_ui_confirmar():
    return fade(mix((ping(880, 0.25, 0.07), 0, 0.6), (ping(1318.5, 0.3, 0.09), 0.06, 0.6)), 0.001, 0.02)


def s_porta():
    d = 0.9
    t = t_axis(d)
    servo = osc(180 + 60 * np.sin(np.pi * t / d), d, 'saw')
    servo = filt(servo, 'bp', [200, 1500]) * env_hump(d, 0.15, 0.5)
    air = filt(noise(0.3), 'bp', [1000, 5000]) * env_exp(0.3, 0.08)
    clunk = thump(150, 60, 0.25, 0.05)
    return fade(mix((air, 0, 0.4), (servo, 0, 0.35), (clunk, d - 0.15, 0.8)))


def s_bau():
    d = 0.9
    creak = svf_bandpass(noise(0.4), sweep(400, 900, 0.4), 12) * env_hump(0.4, 0.5) * 0.6
    notes = [784, 988, 1175, 1568]
    tw = mix(*[(ping(f, 0.5, 0.15, ((1, 1), (2, 0.2))), 0.3 + i * 0.07, 0.35) for i, f in enumerate(notes)])
    return fade(reverb(mix((creak, 0, 1), (tw, 0, 1)), 0.8, 0.3, 6000))


SFX = {
    # comum
    "impacto_leve": s_impacto_leve, "impacto_forte": s_impacto_forte, "dash": s_dash,
    "pulo": s_pulo, "heroi_ferido": s_heroi_ferido, "heroi_caido": s_heroi_caido, "reviver": s_reviver,
    # fênix
    "fenix_garra_A": s_garra_a, "fenix_garra_B": s_garra_b, "fenix_asas": s_asas_fogo,
    "fenix_chama_azul": s_chama_azul, "fenix_mergulho_A": s_mergulho_a, "fenix_mergulho_B": s_mergulho_b,
    "forma_transformacao": s_transformacao, "forma_golpe": s_forma_golpe, "forma_penas": s_penas,
    "forma_investida": s_investida,
    # feixe
    "feixe_disparo_A": s_disparo_a, "feixe_disparo_B": s_disparo_b, "feixe_disparo_forte": s_disparo_forte,
    "feixe_laser_loop": s_laser_loop, "feixe_ruptura": s_ruptura,
    "feixe_aniquilacao_A": s_aniquilacao_a, "feixe_aniquilacao_B": s_aniquilacao_b,
    # mistral
    "mistral_raio_A": s_descarga_a, "mistral_raio_B": s_descarga_b, "mistral_furacao_loop": s_furacao_loop,
    "mistral_vendaval": s_vendaval, "mistral_geada_A": s_geada_a, "mistral_geada_B": s_geada_b,
    # inimigos
    "inimigo_carga": s_inimigo_carga, "inimigo_tiro": s_inimigo_tiro, "drone_tiro": s_drone_tiro,
    "inimigo_morre": s_inimigo_morre, "explosao": s_explosao,
    "chefe_pisao": s_chefe_pisao, "chefe_laser": s_chefe_laser, "chefe_punho": s_chefe_punho,
    "chefe_missil": s_missil, "chefe_alarme": s_alarme_chefe,
    # mundo
    "ui_clique": s_ui_clique, "ui_confirmar": s_ui_confirmar, "porta": s_porta, "bau": s_bau,
}


def loudness(x, rms_db=-17.0, ceiling=0.95):
    """Iguala o volume percebido (RMS) e segura os picos com limitador suave."""
    x = x - np.mean(x)
    rms = np.sqrt(np.mean(x ** 2)) + 1e-9
    x = x * (10 ** (rms_db / 20) / rms)
    over = np.abs(x) > ceiling * 0.7
    if over.any():
        k = ceiling * 0.7
        y = np.sign(x) * (k + (ceiling - k) * np.tanh((np.abs(x) - k) / (ceiling - k)))
        x = np.where(over, y, x)
    return x


def save(path, x):
    x = loudness(x)
    wavfile.write(path, SR, (x * 32767).astype(np.int16))


if __name__ == "__main__":
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    only = sys.argv[2:] or list(SFX)
    for k in only:
        x = SFX[k]()
        save(os.path.join(out, k + ".wav"), trim(x) if not k.endswith("_loop") else x)
        print(k, round(len(x) / SR, 2), "s")
