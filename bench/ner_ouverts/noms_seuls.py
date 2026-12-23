#!/usr/bin/env python3
"""Dernière mesure de P2-625 : noms seuls, modèle compressé, graine neuve.

    python bench/ner_ouverts/noms_seuls.py gliner2 [--compresse rapide|poids]
    python bench/ner_ouverts/noms_seuls.py e3jsi

Règle fixée AVANT la mesure : seuil réglé sur la graine 7 (le moins de
caractères en clair parmi ceux qui touchent au plus 1 % de chaque témoin), puis
une seule mesure sur la graine 2026, jamais regardée. Seul le type « nom » du
modèle est gardé. Aucun appel réseau ; aucune sortie ne cite un texte.

`--compresse` : plongements ramenés à 4 bits par blocs de 32, puis
- `rapide` : couches linéaires de l'encodeur en 8 bits, calcul compris
  (quantification dynamique de PyTorch, par canal) ; les têtes restent en 32 ;
- `poids` : tous les autres poids à deux dimensions en 8 bits, calcul en 32.
La taille est CALCULÉE à partir des poids ; aucun fichier ONNX n'est produit.
"""

import argparse
import json
import os
import subprocess
import sys

import ner_ouverts as n

GRAINES = {"reglage": 7, "mesure": 2026}
CORPUS = ("decision", "decision_temoin", "temoin")
SEUILS = tuple(i / 20 for i in range(2, 19)) + (0.92, 0.94, 0.96, 0.98)
BLOC = 32


def compresser(modele, mode):
    """(modèle compressé, taille calculée en Mo)."""
    import torch
    from torch.ao.quantization import (per_channel_dynamic_qconfig,
                                       quantize_dynamic)

    def arrondir(p, niveaux, bloc):
        b = p.reshape(-1, bloc)
        e = b.abs().amax(1, keepdim=True).clamp_min(1e-9) / niveaux
        p.copy_(((b / e).round().clamp(-niveaux - 1, niveaux) * e)
                .reshape(p.shape))

    octets, vus = 0.0, set()
    plongements = {id(m.weight) for m in modele.modules()
                   if isinstance(m, torch.nn.Embedding)}
    lineaires = {id(m.weight) for m in modele.encoder.modules()
                 if isinstance(m, torch.nn.Linear)}
    with torch.no_grad():
        for p in modele.parameters():
            if id(p) in vus:
                continue
            vus.add(id(p))
            if id(p) in plongements:
                arrondir(p, 7, BLOC)
                # 4 bits par valeur, et une échelle de 16 bits par bloc.
                octets += p.numel() * (0.5 + 2 / BLOC)
            elif mode == "poids" and p.dim() == 2:
                arrondir(p, 127, p.shape[1])
                octets += p.numel() + 4 * p.shape[0]
            elif mode == "rapide" and id(p) in lineaires:
                octets += p.numel()
            else:
                octets += 4 * p.numel()
    if mode == "rapide":
        modele.encoder = quantize_dynamic(
            modele.encoder, {torch.nn.Linear: per_channel_dynamic_qconfig})
    return modele, octets / 1e6


def charger(nom, compresse, racine):
    e = n.entree(n.lire_manifeste(), nom)
    dossier = n.dossier_modele(racine, nom)
    n.verifier_fichiers(e, dossier)
    n.forcer_hors_ligne()
    if not compresse:
        return n.CHARGEURS[e["famille"]](dossier), None
    import gliner2
    origine, taille = gliner2.GLiNER2.from_pretrained, []

    def charge(d):
        m, mo = compresser(origine(d), compresse)
        taille.append(mo)
        return m
    gliner2.GLiNER2.from_pretrained = charge
    try:
        return n.CHARGEURS[e["famille"]](dossier), taille[0]
    finally:
        gliner2.GLiNER2.from_pretrained = origine


def preparer(dossier, graine):
    os.makedirs(dossier, exist_ok=True)
    for script in ("generate_corpus_flou.py", "generate_corpus_decision_ner.py"):
        subprocess.run(
            [sys.executable, os.path.join(n.BENCH, script), "--n", "400",
             "--seed", str(graine), "--out-dir", dossier],
            check=True, stdout=subprocess.DEVNULL)
    for c in n.DECISION:
        os.replace(os.path.join(dossier, f"corpus_{c}_{graine}.jsonl"),
                   os.path.join(dossier, f"corpus_flou_{c}.jsonl"))
    for c in CORPUS:
        n.lancer_ecluse(os.path.join(dossier, f"corpus_flou_{c}.jsonl"),
                        os.path.join(dossier, f"pred_{c}.jsonl"))


def lire(dossier, c):
    corpus = n.load(os.path.join(dossier, f"corpus_flou_{c}.jsonl"))
    seule = n.load(os.path.join(dossier, f"pred_{c}.jsonl"))
    return corpus, seule


def predire_noms(predire, dossier):
    return {c: {i: [e for e in predire(d["text"]) if e["type"] == "nom"]
                for i, d in lire(dossier, c)[0].items()} for c in CORPUS}


def compter(sorties, dossier, seuil):
    """{clair, clair_noms, temoins} ; seuil None : Écluse seule."""
    r = {"clair": 0, "clair_noms": 0, "sensibles": 0, "temoins": {}}
    for c in CORPUS:
        corpus, seule = lire(dossier, c)
        touches = 0
        for i, d in corpus.items():
            masques = list(seule.get(i, {}).get("entities", []))
            if seuil is not None:
                masques += [e for e in sorties[c][i] if e["score"] >= seuil]
            touches += bool(masques)
            couverts = {p for e in masques for p in range(e["start"], e["end"])}
            for g in d["entities"]:
                for p in range(g["start"], g["end"]):
                    if d["text"][p].isspace():
                        continue
                    r["sensibles"] += 1
                    if p not in couverts:
                        r["clair"] += 1
                        r["clair_noms"] += g["type"] == "nom"
        if c in n.TEMOINS:
            r["temoins"][c] = (touches, len(corpus))
    return r


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("modele", choices=("gliner2", "e3jsi"))
    p.add_argument("--compresse", choices=("rapide", "poids"))
    p.add_argument("--modeles", default=n.MODELES)
    a = p.parse_args()
    if a.compresse and a.modele != "gliner2":
        p.error("--compresse : gliner2 seulement")
    predire, taille = charger(a.modele, a.compresse, a.modeles)
    dossiers = {}
    for usage, graine in GRAINES.items():
        dossiers[usage] = os.path.join(n.SORTIES, f"noms_{graine}")
        if not os.path.isfile(os.path.join(dossiers[usage],
                                           f"pred_{CORPUS[-1]}.jsonl")):
            preparer(dossiers[usage], graine)
    reglage = predire_noms(predire, dossiers["reglage"])
    courbe = {s: compter(reglage, dossiers["reglage"], s) for s in SEUILS}
    bons = [s for s, r in courbe.items()
            if all(n.admis(*t) for t in r["temoins"].values())]
    seuil = min(bons, key=lambda s: (courbe[s]["clair"], -s)) if bons else None
    sortie = {"modele": a.modele, "compresse": a.compresse,
              "taille_calculee_mo": taille and round(taille, 1),
              "reglage_ecluse_seule": compter(None, dossiers["reglage"], None),
              "reglage": courbe, "seuil": seuil}
    print(json.dumps(sortie), flush=True)
    if seuil is None:
        print("STOP : aucun seuil ne touche au plus 1 % de chaque témoin.")
        return
    mesure = predire_noms(predire, dossiers["mesure"])
    print(json.dumps({
        "mesure_ecluse_seule": compter(None, dossiers["mesure"], None),
        "mesure": compter(mesure, dossiers["mesure"], seuil)}), flush=True)
    print(json.dumps({"p95_ms_1000_mots": n.p95(
        n.latences_mille_mots(predire, dossiers["mesure"]))}))


if __name__ == "__main__":
    main()
