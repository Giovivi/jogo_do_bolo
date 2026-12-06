"""Ambientes só com gravações prontas: cama (loop) + sons soltos sorteados.
Uso: python3 -W ignore amb_prontos.py <pasta_saida>
"""
import os, sys
import numpy as np
from scipy import signal
import prontos as P

SR = P.SR


def lp(x, f):
    return signal.sosfilt(signal.butter(2, f, "lp", fs=SR, output="sos"), x)


def raw(key):
    return P.load(key)


def fit_loop(x, n):
    """Corta x para n amostras e emenda o fim no começo (loop sem clique)."""
    xf = int(1.5 * SR)
    if len(x) < n + xf:
        x = np.tile(x, int(np.ceil((n + xf) / len(x))))
    return P.loopify(x[:n + xf])


def rmsn(x, db):
    return x * 10 ** (db / 20) / (np.sqrt(np.mean(x ** 2)) + 1e-9)


def bed(*layers, length=None):
    """layers: (key, db, filtro). Primeira camada que é loop pronto define o tamanho."""
    xs = [raw(k) for k, _, _ in layers]
    n = int(length * SR) if length else len(xs[0])
    out = np.zeros(n)
    for x, (k, db, fx) in zip(xs, layers):
        x = fx(x) if fx else x
        x = x[:n] if len(x) >= n and k == layers[0][0] and not length else fit_loop(x, n)
        out += rmsn(x[:n], db)
    pk = np.abs(out).max()
    return out * (0.7 / pk) if pk > 0.7 else out


def ev(key, dur=None, auto=True, start=0.0, hpf=0, rms=-20):
    return lambda: P.cut(key, start=start, dur=dur, auto=auto and dur is not None, hpf=hpf, rms=rms, fout=min(0.3, (dur or 1) * 0.3))


def passos(keys, n=5, gap=0.52):
    def f():
        xs = [P.cut(k, rms=-22) for k in keys]
        rng = np.random.default_rng(len(keys) * 7 + n)
        parts = [(xs[i % len(xs)], max(0.0, i * gap + rng.uniform(-0.03, 0.03)), 0.8 + 0.2 * (i % 2)) for i in range(n)]
        return P.mix(*parts)
    return f


AMB = {
 "selva": {
  "camas": {
   "A": lambda: bed(("oc_WATRFlow_CreekInWoods_LOOP_01", -30, None), ("oc_AMBForst_Forest_LOOP_01", -27, None), length=44.0),
   "B": lambda: bed(("oc_WINDVege_LightWindTreesBirds_LOOP_01", -25, None)),
  },
  "eventos": {
   "passaros": [ev("oc_AMBForst_ForestBirds_OS_01"), ev("oc_AMBForst_ForestBirds_OS_02"), ev("oc_AMBForst_ForestBirds_OS_03")],
   "folhas": [ev("oc_VEGELeaf_MovementThroughBushes_OS_01", 1.6, rms=-24), ev("oc_VEGELeaf_MovementThroughBushes_OS_02", 1.6, rms=-24)],
   "insetos": [ev("oga_insect0", rms=-30), ev("oga_insect3", rms=-30)],
  },
  "tabela": [["passaros", 3.0, 8.0, -10, -2], ["folhas", 6.0, 14.0, -12, -5], ["insetos", 10.0, 22.0, -14, -8]],
 },
 "escola": {
  "camas": {
   "A": lambda: bed(("oc_CRWDConv_Restaurant_LOOP_01", -36, lambda x: lp(x, 900)), ("oc_AMBHome_RoomTone_LOOP_01", -30, None)),
   "B": lambda: bed(("oc_WINDVege_WindTreesBirdsFlies_LOOP_01", -34, lambda x: lp(x, 2500)), ("oc_AMBHome_RoomTone_LOOP_01", -29, None)),
  },
  "eventos": {
   "passos": [passos(["oc_FEETHmn_ShoeWoodWalk_OS_01", "oc_FEETHmn_ShoeWoodWalk_OS_03"], 6), passos(["oc_FEETHmn_ShoeWoodWalk_OS_03", "k_footstep04"], 4, 0.6)],
   "porta": [ev("oc_DOORWood_OfficeDoorClose_OS_01")],
   "sino": [ev("kit_props_shop_bell", rms=-24)],
   "papel": [ev("oc_PAPRHndl_PaperCrumple_OS_01", 1.2), ev("oc_PAPRHndl_BookPageTurns_OS_01", 1.5), ev("kit_foley_paper_touch")],
   "passaro": [ev("oc_AMBForst_ForestBirds_OS_03", rms=-26)],
  },
  "tabela": [["passos", 8.0, 18.0, -12, -6], ["porta", 15.0, 35.0, -14, -8], ["sino", 45.0, 90.0, -12, -8], ["papel", 10.0, 25.0, -14, -8], ["passaro", 12.0, 30.0, -16, -10]],
 },
 "base": {
  "camas": {
   "A": lambda: bed(("oc_AMBInd_RoomToneMachineRoom_LOOP_01", -24, None)),
   "B": lambda: bed(("oc_MACHHvac_HVAC_LOOP_01", -26, None)),
  },
  "eventos": {
   "bipes": [ev("k_computerNoise_000", 1.4), ev("k_computerNoise_001", 1.4), ev("k_computerNoise_002", 1.4), ev("kit_digital_blip_clear"), ev("kit_digital_process_subtle")],
   "vapor": [ev("oga_gas_leak", rms=-22)],
   "metal": [ev("oc_METLImpt_MetalHitSurface_OS_01", hpf=200), ev("oc_METLImpt_MetalHitSurface_OS_03", hpf=200)],
   "radio": [ev("oga_static3", 1.2, rms=-26), ev("kit_digital_radio", rms=-24), ev("kit_digital_interference", rms=-24)],
   "porta": [ev("oc_DOORSlid_SlidingDoorOpen_OS_01")],
   "servo": [ev("oc_MOTRSrvo_Servo_OS_01", 1.5, hpf=150)],
  },
  "tabela": [["bipes", 4.0, 10.0, -14, -8], ["vapor", 12.0, 28.0, -14, -8], ["metal", 14.0, 30.0, -16, -10], ["radio", 18.0, 40.0, -16, -10], ["porta", 25.0, 50.0, -14, -8], ["servo", 15.0, 35.0, -16, -10]],
 },
 "fabrica": {
  "camas": {
   "A": lambda: bed(("oc_MACHMisc_MachineGeneric_LOOP_01", -24, None)),
   "B": lambda: bed(("oc_AMBCnst_ConstructionSiteMedium_LOOP_01", -25, None)),
  },
  "eventos": {
   "prensa": [ev("oc_MACHInd_Hydraulic_OS_01", hpf=150), ev("oc_METLImpt_HammerAnvil_OS_01")],
   "correntes": [ev("oc_CHAINMvmt_ChainsCreepy_OS_01", 2.0, rms=-24), ev("oc_CHAINMvmt_ChainsCreepy_OS_02", 2.0, rms=-24)],
   "vapor": [ev("oga_gas_leak", rms=-22)],
   "metal": [ev("oc_METLImpt_HammerAnvilAmbient_OS_01", 2.0, rms=-24), ev("oc_METLImpt_MetalHitSurface_OS_03", hpf=200)],
   "bip": [ev("kit_digital_blip_clear")],
  },
  "tabela": [["prensa", 6.0, 14.0, -12, -6], ["correntes", 10.0, 24.0, -14, -8], ["vapor", 10.0, 22.0, -14, -8], ["metal", 8.0, 20.0, -16, -10], ["bip", 14.0, 30.0, -16, -10]],
 },
}


def build(out, preview=True, dur=40.0, seed=3):
    os.makedirs(out, exist_ok=True)
    for lugar, d in AMB.items():
        evs = {}
        for nome, fs in d["eventos"].items():
            evs[nome] = [f() for f in fs]
            for i, x in enumerate(evs[nome]):
                P.save(os.path.join(out, f"amb_{lugar}_{nome}_{i + 1}.wav"), x)
        for k, f in d["camas"].items():
            c = f()
            P.save(os.path.join(out, f"amb_{lugar}_cama_{k}.wav"), c)
            if not preview:
                continue
            rng = np.random.default_rng(seed)
            n = int(dur * SR)
            y = np.resize(c, n).copy()
            for nome, a, b, va, vb in d["tabela"]:
                t = rng.uniform(1.0, a)
                while t < dur - 1:
                    x = evs[nome][rng.integers(len(evs[nome]))] * 10 ** (rng.uniform(va, vb) / 20)
                    i = int(t * SR); m = min(len(x), n - i)
                    y[i:i + m] += x[:m]
                    t += rng.uniform(a, b)
            y = P.fade(y, 0.5, 1.5)
            pk = np.abs(y).max()
            P.save(os.path.join(out, f"preview_{lugar}_{k}.wav"), y * (0.89 / pk if pk > 0.89 else 1))


if __name__ == "__main__":
    build(sys.argv[1])
