"""Prepara os sons prontos (CC0 / domínio público / CC BY) para o jogo.

Fontes em sons/fontes/ (ver CREDITOS.md). Converte para 44,1 kHz mono,
iguala o volume e, quando faz sentido, soma camadas da síntese.
Uso: python3 reais.py <pasta_saida>
"""
import os, subprocess, sys, io
import numpy as np
from scipy.io import wavfile
import synth as S

F = os.path.join(os.path.dirname(os.path.abspath(__file__)), "fontes")


def load(name):
    w = subprocess.run(["ffmpeg", "-v", "error", "-i", os.path.join(F, name), "-ac", "1", "-ar", str(S.SR), "-f", "wav", "-"], capture_output=True, check=True).stdout
    sr, x = wavfile.read(io.BytesIO(w))
    return x.astype(float) / 32768


def find(prefix):
    return sorted(f for f in os.listdir(F) if f.startswith(prefix))


def arcade(x, heavy):
    """Soco 'clássico de luta': ataque mais seco, grave reforçado e um estalo."""
    body = S.filt(x, 'lp', 900) * (1.6 if heavy else 1.2)
    snap = S.filt(S.noise(0.035), 'bp', [1500, 6000]) * S.env_exp(0.035, 0.006, 0.0005)
    sub = S.thump(110 if heavy else 150, 45, 0.3, 0.09 if heavy else 0.05)
    y = S.mix((S.drive(x + body, 2.2), 0, 1.0), (snap, 0, 0.5), (sub, 0, 0.7 if heavy else 0.4))
    return S.reverb(y, 0.35, 0.12, 2500) if heavy else y


def build(out):
    os.makedirs(out, exist_ok=True)
    res = {}
    km = find("impact_punch_medium")
    kh = find("impact_punch_heavy")
    om = find("FGHTImpt_PunchRegular")
    oh = find("FGHTImpt_PunchHarder") + find("FGHTImpt_PunchHardest")
    sets = {
        "A": (km, kh, None),
        "B": (om, oh, None),
        "C": (km, kh, arcade),
    }
    for k, (lev, fort, fx) in sets.items():
        for tag, files, heavy in (("leve", lev, False), ("forte", fort, True)):
            for i, f in enumerate(files):
                x = load(f)
                if fx:
                    x = fx(x, heavy)
                S.save(os.path.join(out, f"soco_{tag}_{k}_{i + 1}.wav"), S.trim(x))
    return res


# ------------------------------------------------------------------ grito da fênix

from scipy import signal as _sig


def denoise(x, noise_part, amount=1.5):
    f, t, Z = _sig.stft(x, S.SR, nperseg=2048)
    _, _, N = _sig.stft(noise_part, S.SR, nperseg=2048)
    prof = np.median(np.abs(N), axis=1, keepdims=True)
    mag = np.maximum(np.abs(Z) - amount * prof, 0.08 * np.abs(Z))
    _, y = _sig.istft(mag * np.exp(1j * np.angle(Z)), S.SR, nperseg=2048)
    return y[:len(x)]


def seg(x, a, b):
    return x[int(a * S.SR):int(b * S.SR)]


def pitch(x, semis):
    k = 2 ** (semis / 12)
    idx = np.arange(0, len(x) - 1, k)
    return np.interp(idx, np.arange(len(x)), x)


def mythic(cry, low=-5, fire=0.35):
    """Grito de ave mítica: o grito + uma cópia mais grave + chama + eco."""
    cry = S.filt(cry, 'hp', 300)
    big = pitch(cry, low)
    flame = S.fire_bed(len(big) / S.SR + 0.3) * S.env_hump(len(big) / S.SR + 0.3, 0.3, 1.0)
    y = S.mix((cry, 0, 1.0), (big, 0, 0.55), (flame, 0, fire))
    return S.reverb(S.fade(y, 0.01, 0.15), 1.4, 0.3, 6000)


def gritos():
    rh = load("Roadside_Hawk_Belize.mp3")
    rh = denoise(rh, seg(rh, 2.0, 3.4))
    sh = load("Screaming_Hawk.wav")
    out = {
        "A": mythic(seg(rh, 3.62, 4.95)),
        "B": mythic(seg(sh, 0.0, 1.7) * np.linspace(1, 0.2, int(1.7 * S.SR)) ** 0.7, -4),
        "C": mythic(seg(rh, 0.62, 1.75), -7, 0.5),
    }
    return out


def build_mergulho(out):
    os.makedirs(out, exist_ok=True)
    for k, cry in gritos().items():
        S.save(os.path.join(out, f"fenix_grito_{k}.wav"), S.trim(cry))
        fall = S.whoosh(0.7, 300, 2600, q=2.0, peak=0.9)
        boom = S.mix((S.explosion(1.8), 0, 1), (S.fire_bed(1.8) * S.env_exp(1.8, 0.6), 0, 0.6))
        t_fall = 1.0
        x = S.mix((cry, 0, 0.9), (fall, t_fall, 0.7), (boom, t_fall + 0.7, 0.9))
        S.save(os.path.join(out, f"fenix_mergulho_{k}.wav"), S.trim(x))


def build_portas(out):
    os.makedirs(out, exist_ok=True)
    for nome, f in (("porta_escola_A", "kenney_rpg_doorOpen_1.ogg"), ("porta_escola_B", "DOORWood_FrontDoorOpen_OS_01.ogg"),
                    ("porta_base_A", "kenney_scifi_doorOpen_000.ogg"), ("porta_base_B", "DOORSlid_SlidingDoorOpen_OS_01.ogg")):
        S.save(os.path.join(out, nome + ".wav"), S.trim(load(f)))


if __name__ == "__main__":
    build(sys.argv[1])
    build_mergulho(sys.argv[1])
    build_portas(sys.argv[1])
