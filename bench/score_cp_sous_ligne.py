#!/usr/bin/env python3
"""Synthèse de la mesure P2-382 : code postal et commune sous une ligne de
nom ou d'établissement.

Chemin mesuré : les sorties de `packages/ecluse_redact/bin/run_redact_bench.dart`,
qui appelle `Ecluse.redact` (chemin du produit), pas le moteur seul.

Groupe `cp_sous_ligne`, par famille et par axe (vide, forme, casse, suite) :
- code postal en clair : au moins un chiffre du code postal n'est couvert par
  aucune entité ;
- commune en clair : au moins un caractère de la commune n'est couvert par
  aucune entité (formes `cp_commune` seulement) ;
- code postal ET commune en clair : les deux ensemble ;
- ligne précédente en clair (information, hors sujet de la mesure) : au moins
  un caractère du nom ou de l'établissement annoté n'est couvert par rien.
Groupe `temoin_nombre` (faux positifs) : documents où au moins un chiffre du
nombre est couvert par une entité, avec le type de la première entité qui le
couvre. Un document refusé par le produit est compté à part, jamais ignoré.

Usage :
    python3 bench/score_cp_sous_ligne.py corpus.jsonl sortie.jsonl
"""

import collections
import json
import sys

AXES = ["famille", "vide", "forme", "casse", "suite"]


def lit(chemin):
    with open(chemin, encoding="utf-8") as f:
        return [json.loads(l) for l in f if l.strip()]


def couverture(sortie):
    s = set()
    for e in sortie.get("entities", []):
        s.update(range(e["start"], e["end"]))
    return s


def types_sur(sortie, plage):
    return {e["type"] for e in sortie.get("entities", [])
            if set(range(e["start"], e["end"])) & plage}


def mesure(doc, sortie):
    tout = couverture(sortie)
    r = collections.Counter()
    r["docs"] = 1
    cp = set(range(doc["cp"]["start"], doc["cp"]["end"]))
    if doc["groupe"] == "temoin_nombre":
        masque = bool(cp & tout)
        r["nombre_masque"] = int(masque)
        for t in types_sur(sortie, cp):
            r[f"nombre_masque_type_{t}"] += 1
        return r
    cp_clair = bool(cp - tout)
    r["cp_clair"] = int(cp_clair)
    if "commune" in doc:
        com = set(range(doc["commune"]["start"], doc["commune"]["end"]))
        commune_clair = bool(com - tout)
        r["avec_commune"] = 1
        r["commune_clair"] = int(commune_clair)
        r["cp_et_commune_clair"] = int(cp_clair and commune_clair)
        r["cp_clair_avec_commune"] = int(cp_clair)
    if "avant" in doc:
        av = set(range(doc["avant"]["start"], doc["avant"]["end"]))
        r["avant_annote"] = 1
        r["avant_clair"] = int(bool(av - tout))
    return r


def synthese(docs, sorties):
    par_id = {s["id"]: s for s in sorties}
    if set(par_id) != {d["id"] for d in docs} or len(sorties) != len(docs):
        raise ValueError("sorties et corpus ne couvrent pas les mêmes documents")
    lignes = collections.OrderedDict()
    for d in docs:
        s = par_id[d["id"]]
        cles = [(d["groupe"], "TOTAL", "")]
        cles += [(d["groupe"], a, d[a]) for a in AXES
                 if not (d["groupe"] == "temoin_nombre" and a == "forme")]
        # Croisement qui décide du résultat : famille × ligne vide × forme.
        if d["groupe"] == "cp_sous_ligne":
            cles.append((d["groupe"], "famille/vide/forme",
                         f"{d['famille']}/{d['vide']}/{d['forme']}"))
        else:
            cles.append((d["groupe"], "famille/vide",
                         f"{d['famille']}/{d['vide']}"))
        for cle in cles:
            L = lignes.setdefault(cle, collections.Counter())
            if s.get("refuse"):
                L["docs"] += 1
                L["refus"] += 1
            else:
                L.update(mesure(d, s))
    return lignes


def imprime(lignes):
    for (groupe, axe, val), L in lignes.items():
        tete = f"cp-sous-ligne {groupe} {axe}={val or 'tous'}  docs {L['docs']}  "
        if groupe == "temoin_nombre":
            types = " ".join(f"{k[len('nombre_masque_type_'):]}={v}"
                             for k, v in sorted(L.items())
                             if k.startswith("nombre_masque_type_"))
            print(f"{tete}nombre masqué à tort {L['nombre_masque']}/{L['docs']}"
                  f"  ({types or 'aucun'})  refus {L['refus']}")
            continue
        print(f"{tete}code postal en clair {L['cp_clair']}/{L['docs']}  "
              f"commune en clair {L['commune_clair']}/{L['avec_commune']}  "
              f"code postal ET commune en clair {L['cp_et_commune_clair']}/"
              f"{L['avec_commune']}  "
              f"ligne précédente en clair {L['avant_clair']}/{L['avant_annote']}"
              f"  refus {L['refus']}")


def main():
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    imprime(synthese(lit(sys.argv[1]), lit(sys.argv[2])))


if __name__ == "__main__":
    main()
