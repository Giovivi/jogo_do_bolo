"""Sons prontos (sem síntese): só corte, fade, filtro de grave, volume e emenda de loop.
Uso: python3 -W ignore prontos.py <pasta_src> <pasta_saida>
"""
import os, sys, io, subprocess
import numpy as np
from scipy.io import wavfile
from scipy import signal

SR = 44100
SRC = sys.argv[1] if len(sys.argv) > 1 else "src"
FONTES_V1 = "/mnt/project-files/sons/fontes"  # e sons/fontes2 como <pasta_src>


def load(key):
    for d in (SRC, FONTES_V1):
        for f in os.listdir(d):
            if os.path.splitext(f)[0] == key or f == key:
                w = subprocess.run(["ffmpeg", "-v", "error", "-i", os.path.join(d, f), "-ac", "1", "-ar", str(SR), "-f", "wav", "-"], capture_output=True, check=True).stdout
                return wavfile.read(io.BytesIO(w))[1].astype(float) / 32768
    raise FileNotFoundError(key)


def loudest(x, dur):
    n = int(dur * SR)
    if len(x) <= n:
        return 0
    h = 441
    e = (x[:len(x) // h * h] ** 2).reshape(-1, h).sum(1)
    w = max(1, n // h)
    if len(e) <= w:
        return 0
    c = np.cumsum(np.r_[0, e])
    return int(np.argmax(c[w:] - c[:-w])) * h


def hp(x, f):
    sos = signal.butter(2, f, "hp", fs=SR, output="sos")
    return signal.sosfilt(sos, x)


def fade(x, a=0.003, b=0.08):
    x = x.copy(); na, nb = int(a * SR), min(int(b * SR), len(x) // 2)
    if na: x[:na] *= np.linspace(0, 1, na)
    if nb: x[-nb:] *= np.linspace(1, 0, nb) ** 1.5
    return x


def trim(x, th=-50):
    a = np.abs(x); lim = a.max() * 10 ** (th / 20)
    i = np.where(a > lim)[0]
    return x[max(0, i[0] - 64):i[-1] + 1] if len(i) else x


def level(x, rms_db=-15, win=0.3):
    n = min(len(x), int(win * SR))
    st = loudest(x, win)
    r = np.sqrt(np.mean(x[st:st + n] ** 2)) + 1e-9
    y = x * 10 ** (rms_db / 20) / r
    pk = np.abs(y).max()
    return y * (0.89 / pk) if pk > 0.89 else y


def loopify(x, xf=1.5):
    """Emenda o fim no começo com crossfade (para tocar em loop sem clique)."""
    n = int(min(xf, len(x) / SR / 4) * SR)
    a, b = x[:n], x[-n:]
    t = np.linspace(0, np.pi / 2, n)
    y = x[n:].copy()
    y[-n:] = b * np.cos(t) + a * np.sin(t)
    return y


def cut(key, start=0.0, dur=None, hpf=0, rms=-15, fin=0.003, fout=0.08, loop=False, auto=False):
    x = load(key)
    if auto and dur:
        i = loudest(x, dur)
    else:
        i = int(start * SR)
    x = x[i:i + int(dur * SR)] if dur else x[i:]
    if hpf:
        x = hp(x, hpf)
    if loop:
        x = loopify(x)
        return level(x, rms, win=min(3.0, len(x) / SR))
    x = trim(x)
    return level(fade(x, fin, fout), rms)


def mix(*parts):
    n = max(int(t * SR) + len(x) for x, t, g in parts)
    y = np.zeros(n)
    for x, t, g in parts:
        i = int(t * SR); y[i:i + len(x)] += x * g
    return y


def save(path, x):
    wavfile.write(path, SR, (np.clip(x, -1, 1) * 32767).astype(np.int16))


C = cut
EFEITOS = {
 "dash": {"A": lambda: C("kit_whoosh_fast_hard"), "B": lambda: C("oc_WHSH_WhooshMedium_OS_01"), "C": lambda: C("oga_dashwoosh", dur=0.45, auto=True)},
 "pulo": {"A": lambda: C("oc_CLOTHMvmt_ClothingMovement_OS_01", rms=-20), "B": lambda: C("kit_whoosh_fast_soft", rms=-20), "C": lambda: C("oga_jump", rms=-20)},
 "heroi_ferido": {"A": lambda: C("oga_hurt01"), "B": lambda: C("oc_VOXMale_Male01Hurt_OS_01"), "C": lambda: C("oc_VOXFem_Female01Hurt_OS_01")},
 "heroi_caido": {"A": lambda: C("oc_VOXMale_Male01Death_OS_01"), "B": lambda: C("kit_notification_failure_fall"), "C": lambda: C("kit_impact_heavy_hard", hpf=120)},
 "reviver": {"A": lambda: C("cb_heal1", rms=-17), "B": lambda: C("oga_cure1", rms=-17), "C": lambda: C("oga_health_restore", rms=-17)},
 "fenix_garra": {"A": lambda: C("cb_knife_slice"), "B": lambda: C("kit_swish_hard"), "C": lambda: C("oc_WEAPSwrd_Sword_OS_01", dur=0.6, auto=True)},
 "fenix_asas": {"A": lambda: C("oc_CLOTHFlp_FlagFlapping_LOOP_01", dur=0.9, auto=True, fout=0.25), "B": lambda: C("kit_whoosh_medium_hard"), "C": lambda: C("oc_SWSH_Swoosh_OS_02")},
 "fenix_chama_azul": {"A": lambda: C("cb_fire3", hpf=250), "B": lambda: C("cb_fire5", hpf=250), "C": lambda: C("k_thrusterFire_000", dur=1.2, auto=True, fout=0.4)},
 "forma_transformacao": {"A": lambda: C("cb_chargemagic"), "B": lambda: C("oc_MAGSpel_MagicSpell_OS_01", hpf=200), "C": lambda: C("kit_riser_2s_strong")},
 "forma_golpe": {"A": lambda: C("cb_fire1", dur=1.1, hpf=250, fout=0.4), "B": lambda: C("cb_fire5", dur=1.1, hpf=250, fout=0.4), "C": lambda: C("cb_impact01", hpf=200)},
 "forma_penas": {"A": lambda: C("kit_swish_medium"), "B": lambda: C("cb_knife_slice2"), "C": lambda: C("k_laserSmall_000", hpf=200)},
 "forma_investida": {"A": lambda: C("kit_whoosh_slow_hard"), "B": lambda: C("cb_fire3", hpf=250), "C": lambda: C("oga_boost")},
 "fenix_queda": {"A": lambda: C("kit_whoosh_slow_hard"), "B": lambda: C("kit_reverse_whoosh_short_strong"), "C": lambda: C("kit_faller_1s_strong")},
 "fenix_impacto": {"A": lambda: C("cb_fire1", hpf=300, dur=1.6, fout=0.6), "B": lambda: C("cb_blast2", hpf=300), "C": lambda: C("cb_earth2", hpf=300)},
 "fenix_grito": {"A": lambda: C("Screaming_Hawk", dur=1.7, fout=0.6, hpf=300, rms=-14),
                 "B": lambda: level(mix((C("Screaming_Hawk", dur=1.7, fout=0.6, hpf=300, rms=-14), 0, 1), (C("cb_fire5", hpf=300, rms=-20), 0.05, 1)), -14)},
 "feixe_disparo": {"A": lambda: C("cb_laser_pistol2", dur=0.5, fout=0.2), "B": lambda: C("k_laserSmall_000", hpf=200), "C": lambda: C("k_laserRetro_002"), "D": lambda: C("oga_springspring_snd_gunshot1", dur=0.6, hpf=90)},
 "feixe_disparo_forte": {"A": lambda: C("cb_laser_rifle3", hpf=300, dur=1.0, fout=0.4), "B": lambda: C("k_laserLarge_000", hpf=300), "C": lambda: C("cb_heavyshot1", hpf=300)},
 "feixe_laser_loop": {"A": lambda: C("cb_beam1", start=0.6, dur=3.0, hpf=250, loop=True, rms=-17), "B": lambda: C("oga_laserbeam", start=0.5, dur=2.5, loop=True, rms=-17), "C": lambda: C("cb_beam2", start=1.0, dur=5.0, hpf=250, loop=True, rms=-17)},
 "feixe_ruptura": {"A": lambda: C("k_forceField_000", hpf=200), "B": lambda: C("cb_emp1", hpf=200), "C": lambda: C("cb_gravity1", hpf=200)},
 "feixe_aniquilacao": {"A": lambda: C("cb_zaplauncher1", hpf=250), "B": lambda: C("cb_electricexpl", hpf=300), "C": lambda: C("cb_beam4", dur=2.2, auto=True, hpf=300, fout=0.6)},
 "mistral_raio": {"A": lambda: C("cb_light1", hpf=200, dur=1.6, fout=0.6), "B": lambda: C("cb_electrozap", hpf=200), "C": lambda: C("oga_lightningstrike", dur=1.6, auto=True, fout=0.6)},
 "mistral_furacao_loop": {"A": lambda: C("oga_windy", start=40, dur=10, loop=True, rms=-17), "B": lambda: C("oga_storm_arwen", dur=10, auto=True, hpf=120, loop=True, rms=-17)},
 "mistral_vendaval": {"A": lambda: C("cb_wind1", hpf=150), "B": lambda: C("cb_wind3", hpf=150), "C": lambda: C("kit_whoosh_medium_hard")},
 "mistral_geada": {"A": lambda: C("cb_ice1", hpf=200), "B": lambda: C("cb_ice3", hpf=300), "C": lambda: C("cb_breakglass1")},
 "inimigo_carga": {"A": lambda: C("cb_charge07", dur=1.0, hpf=200, fout=0.2), "B": lambda: C("oga_chargestart", dur=1.0, fout=0.2), "C": lambda: C("kit_reverse_whoosh_short_strong")},
 "inimigo_morre": {"A": lambda: C("oc_VOXMale_Male02Death_OS_01"), "B": lambda: C("oga_elec_death")},
 "explosao": {"A": lambda: C("cb_crunch2", hpf=300), "B": lambda: C("fg_explosion1", hpf=300), "C": lambda: C("oga_mech_expl", hpf=300)},
 "chefe_pisao": {"A": lambda: C("kit_impact_heavy_hard", hpf=150), "B": lambda: C("k_impactMetal_000", hpf=150), "C": lambda: C("cb_earth2", hpf=200)},
 "chefe_laser": {"A": lambda: C("cb_beam2", dur=2.0, auto=True, hpf=250, fout=0.5), "B": lambda: C("oga_laserbeam", dur=2.0, fout=0.5), "C": lambda: C("cb_beam1", dur=2.0, hpf=250, fout=0.5)},
 "chefe_punho": {"A": lambda: C("k_impactMetal_003", hpf=400), "B": lambda: C("oc_METLImpt_MetalHitSurface_OS_03", hpf=400), "C": lambda: C("oc_METLImpt_HammerAnvil_OS_01", hpf=400)},
 "chefe_missil_lancamento": {"A": lambda: C("fg_missile", hpf=300), "B": lambda: C("oga_boost"), "C": lambda: C("k_thrusterFire_000", dur=0.8, auto=True, hpf=300, fout=0.3)},
 "chefe_missil_explosao": {"A": lambda: C("cb_blast1", hpf=300), "B": lambda: C("fg_explosion2", hpf=300), "C": lambda: C("cb_retroexpl_short", hpf=300)},
 "chefe_alarme": {"A": lambda: C("oga_alarm2", dur=1.6, fout=0.3), "B": lambda: C("kit_digital_breach"), "C": lambda: C("oc_UIAlert_ScifiHightechError_OS_01")},
 "ui_clique": {"A": lambda: C("k_click_002", fout=0.003), "B": lambda: C("k_select_001", fout=0.01), "C": lambda: C("kit_click_button_firm", fout=0.003)},
 "ui_confirmar": {"A": lambda: C("k_confirmation_001"), "B": lambda: C("oc_UIClick_ScifiHightechConfirm_OS_01"), "C": lambda: C("k_confirmation_002")},
 "bau": {"A": lambda: C("oc_OBJLug_CaseOpen_OS_01"), "B": lambda: C("kit_props_box_open"), "C": lambda: C("k_metalLatch")},
}


def build_efeitos(out, only=None):
    os.makedirs(out, exist_ok=True)
    for nome, opts in EFEITOS.items():
        for k, f in opts.items():
            if only and (nome, k) not in only:
                continue
            save(os.path.join(out, f"{nome}_{k}.wav"), f())


if __name__ == "__main__":
    build_efeitos(sys.argv[2])
