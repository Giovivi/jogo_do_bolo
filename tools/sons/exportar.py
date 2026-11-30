"""Gera os .ogg finais do jogo (escolhas da Vivi de 30/11/2026) em <repo>/assets/sons/.

Uso: python3 -W ignore exportar.py <repo>
"""
import os, sys, subprocess, shutil, tempfile
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import synth as S
import reais as R
import ambiente as A

# nome no jogo: função de síntese
SINTESE = {
    "dash": "dash", "pulo": "pulo", "heroi_ferido": "heroi_ferido", "heroi_caido": "heroi_caido", "reviver": "reviver",
    "fenix_garra": "fenix_garra_A", "fenix_asas": "fenix_asas", "fenix_chama_azul": "fenix_chama_azul",
    "forma_transformacao": "forma_transformacao", "forma_golpe": "forma_golpe", "forma_penas": "forma_penas",
    "forma_investida": "forma_investida",
    "feixe_disparo": "feixe_disparo_A", "feixe_disparo_forte": "feixe_disparo_forte", "feixe_laser_loop": "feixe_laser_loop",
    "feixe_ruptura": "feixe_ruptura", "feixe_aniquilacao": "feixe_aniquilacao_A",
    "mistral_raio": "mistral_raio_A", "mistral_furacao_loop": "mistral_furacao_loop", "mistral_vendaval": "mistral_vendaval",
    "mistral_geada": "mistral_geada_A",
    "inimigo_carga": "inimigo_carga", "inimigo_tiro": "inimigo_tiro", "drone_tiro": "drone_tiro",
    "inimigo_morre": "inimigo_morre", "explosao": "explosao",
    "chefe_pisao": "chefe_pisao", "chefe_laser": "chefe_laser", "chefe_punho": "chefe_punho",
"chefe_alarme": "chefe_alarme",
    "ui_clique": "ui_clique", "ui_confirmar": "ui_confirmar", "bau": "bau",
}

PORTAS = {"porta_escola": "B", "porta_base": "B"}


def ogg(wav, out, q=5):
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", str(q), out], check=True)


def main(repo):
    dst = os.path.join(repo, "assets", "sons")
    os.makedirs(dst, exist_ok=True)
    tmp = tempfile.mkdtemp()
    for game_name, fn in SINTESE.items():
        x = S.SFX[fn]()
        p = os.path.join(tmp, game_name + ".wav")
        S.save(p, x if game_name.endswith("_loop") else S.trim(x))
        ogg(p, os.path.join(dst, game_name + ".ogg"))
    # reais: socos B (Oculus), grito B, impacto do mergulho, portas
    rdir = os.path.join(tmp, "reais")
    R.build(rdir)
    R.build_mergulho(rdir)
    R.build_portas(rdir)
    for tag in ("leve", "forte"):
        files = sorted(f for f in os.listdir(rdir) if f.startswith(f"soco_{tag}_B_"))
        for i, f in enumerate(files):
            ogg(os.path.join(rdir, f), os.path.join(dst, f"soco_{tag}_{i + 1}.ogg"))
    ogg(os.path.join(rdir, "fenix_grito_B.wav"), os.path.join(dst, "fenix_grito.ogg"))
    for n, k in PORTAS.items():
        ogg(os.path.join(rdir, f"{n}_{k}.wav"), os.path.join(dst, n + ".ogg"))
    # mergulho: só a queda e o impacto (o grito toca na subida)
    fall = S.whoosh(0.7, 300, 2600, q=2.0, peak=0.9)
    p = os.path.join(tmp, "q.wav"); S.save(p, S.fade(fall)); ogg(p, os.path.join(dst, "fenix_queda.ogg"))
    boom = S.filt(S.reverb(S.mix((S.explosion(1.8), 0, 1), (S.fire_bed(1.8) * S.env_exp(1.8, 0.6), 0, 0.6)), 1.1, 0.25), 'hp', 350)
    p = os.path.join(tmp, "i.wav"); S.save(p, S.trim(S.fade(boom))); ogg(p, os.path.join(dst, "fenix_impacto.ogg"))
    # mísseis do chefe: lançamento (assobio) e explosão separados
    d = 0.8
    wh = S.mix((S.osc(S.sweep(2400, 900, d), d) * S.env_hump(d, 0.7) * 0.4, 0, 1), (S.filt(S.noise(d), 'bp', [800, 4000]) * S.env_hump(d, 0.8) * 0.5, 0, 1))
    p = os.path.join(tmp, "ml.wav"); S.save(p, S.fade(wh)); ogg(p, os.path.join(dst, "chefe_missil_lancamento.ogg"))
    p = os.path.join(tmp, "me.wav"); S.save(p, S.trim(S.fade(S.reverb(S.explosion(1.3, 55, 1600), 1.0, 0.25)))); ogg(p, os.path.join(dst, "chefe_missil_explosao.ogg"))
    # ambientes
    adir = os.path.join(tmp, "amb")
    A.build(adir)
    for f in os.listdir(adir):
        if f.startswith("amb_"):
            ogg(os.path.join(adir, f), os.path.join(dst, f[:-4] + ".ogg"), 4)
    shutil.rmtree(tmp)
    print(len(os.listdir(dst)), "arquivos em", dst)


if __name__ == "__main__":
    main(sys.argv[1])
