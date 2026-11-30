"""Gera os .ogg do jogo a partir dos sons prontos (escolhas da Vivi na prancha v6, 30/11/2026).

Uso: python3 -W ignore exportar_prontos.py <pasta_fontes> <repo>
Mantém como estão: socos, portas e os 4 sons da Sentinela que ela preferiu antes
(chefe_pisao, chefe_punho, chefe_missil_lancamento, chefe_missil_explosao).
"""
import os, sys, subprocess, tempfile, shutil
import numpy as np
import prontos as P
import amb_prontos as A

# nome no jogo: escolha(s) na prancha (várias = variações sorteadas no jogo)
ESCOLHAS = {
    "dash": "AB", "pulo": "AB",
    "heroi_ferido": "B", "heroi_ferida": ("heroi_ferido", "C"),
    "heroi_caido": "A", "reviver": "A",
    "fenix_garra": "B", "fenix_asas": "B", "fenix_chama_azul": "B", "fenix_grito": "B",
    "fenix_queda": "A", "fenix_impacto": "A",
    "forma_transformacao": "C", "forma_golpe": "B", "forma_penas": "A", "forma_investida": "A",
    "feixe_disparo": "A", "feixe_disparo_forte": "A", "feixe_laser_loop": "A", "feixe_ruptura": "A", "feixe_aniquilacao": "C",
    "mistral_raio": "A", "mistral_furacao_loop": "A", "mistral_vendaval": "A", "mistral_geada": "A",
    "inimigo_carga": "A", "inimigo_morre": "AB", "explosao": "A",
    "chefe_alarme": "A", "chefe_laser": "C",
    "ui_clique": "B", "ui_confirmar": "B", "bau": "A",
}
TIROS = {"inimigo_tiro": "tiro_agente_B", "drone_tiro": "tiro_drone_C"}
CAMAS = {"selva": "A", "escola": "A", "base": "A", "fabrica": "A"}
MANTER = ("soco_", "porta_", "chefe_pisao", "chefe_punho", "chefe_missil_lancamento", "chefe_missil_explosao")


def ogg(wav, out, q=5):
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", str(q), out], check=True)


def put(x, dst, name, tmp, q=5):
    p = os.path.join(tmp, name + ".wav")
    P.save(p, x)
    ogg(p, os.path.join(dst, name + ".ogg"), q)


def main(reais_dir, repo):
    dst = os.path.join(repo, "assets", "sons")
    removed = []
    for f in os.listdir(dst):
        if f.endswith((".ogg", ".ogg.import")) and not f.startswith(MANTER):
            os.remove(os.path.join(dst, f)); removed.append(f)
    tmp = tempfile.mkdtemp()
    for nome, esc in ESCOLHAS.items():
        src, labs = (esc if isinstance(esc, tuple) else (nome, esc))
        for i, l in enumerate(labs):
            x = P.EFEITOS[src][l]()
            put(x, dst, nome if len(labs) == 1 else f"{nome}_{i + 1}", tmp)
    for nome, f in TIROS.items():
        ogg(os.path.join(reais_dir, f + ".wav"), os.path.join(dst, nome + ".ogg"))
    for lugar, d in A.AMB.items():
        c = d["camas"][CAMAS[lugar]]()
        c = c * 10 ** (-17 / 20) / (np.sqrt(np.mean(c ** 2)) + 1e-9)
        pk = np.abs(c).max()
        put(c * (0.89 / pk if pk > 0.89 else 1), dst, f"amb_{lugar}_cama", tmp, 4)
        for nome, fs in d["eventos"].items():
            for i, f in enumerate(fs):
                put(P.level(f(), -14), dst, f"amb_{lugar}_{nome}_{i + 1}", tmp, 4)
    shutil.rmtree(tmp)
    print("removidos", len(removed), "| agora", len([f for f in os.listdir(dst) if f.endswith('.ogg')]), "ogg")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
