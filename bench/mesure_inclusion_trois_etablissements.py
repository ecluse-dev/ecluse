#!/usr/bin/env python3
"""Mesure P2-570 : le tableau 2 de #946 (P2-566) rejoué avec
`Dossier(regle: RegleNoms.inclusion)`, et un texte à trois établissements
(chemin `Ecluse.redact`).

Pourquoi. P2-566 a chiffré le sur-masquage de #929 (prolongation d'un nom
d'établissement lu en texte sans casse) sans option, sur des textes à **un**
établissement. Deux questions restaient ouvertes (décision 115) :
1. un `Dossier` à règle d'inclusion (N2) change-t-il quelque chose aux
   empans masqués ? La règle ne porte que sur les jetons de noms, pas sur le
   choix des caractères masqués : le tableau le vérifie, il ne le suppose pas ;
2. quand un même texte porte trois établissements, la prolongation de l'un
   mord-elle sur le voisin, ou laisse-t-elle en clair ce que les trois
   fragments, lus séparément, masquent (leçon de P2-344 → P2-352) ?

Ce que le script produit.
- Tableau A : tableau 2 de #946 (part de #929, parent de la fusion contre
  l'arbre mesuré), mêmes 820 témoins, graine 42, mais sur les empans
  `Dossier(regle: inclusion)` des deux arbres.
- Tableau B : pour chaque famille et casse des témoins de #946, mots masqués
  sans règle et avec inclusion, et nombre de mots dont le masquage diffère
  (dans un sens ou l'autre). Attendu : 0 ; sinon, c'est un défaut de la règle.
- Tableau D : dossier partagé contre dossier neuf (documents moins masqués).
- Tableau C : textes à trois établissements. Pour chaque famille et casse :
  mots masqués dans le texte entier, mots masqués dans les trois fragments
  lus **séparément**, mots gagnés par la proximité (masqués dans le texte
  seulement) et mots perdus (masqués dans un fragment, en clair dans le texte),
  sous les deux chemins. « Perdu » est le chiffre dangereux : une donnée que
  le fragment seul aurait masquée part en clair parce qu'un voisin est là.
  Les fragments portent aussi des noms de personnes inventés : leur nom entier
  en clair est compté à part.

Chemin mesuré : `Ecluse.redact` (`bench/run_spans.dart`), sans option puis avec
`Dossier(regle: RegleNoms.inclusion)`. Ce que reçoit le LLM est le texte masqué
de `Ecluse.redact` : ni le moteur seul (`ecluse_core`), ni `run_ecluse.dart`.
`run_spans.dart` donne un `Dossier` neuf par texte ; le tableau D rejoue les
fragments puis le texte entier dans **le même** dossier
(`bench/run_spans_dossier_partage.dart`) pour exercer l'état entre documents.

Données : textes entièrement fabriqués ; noms et prénoms inventés ; communes et
organismes publics seulement.

Usage (racine du dépôt, après `melos bootstrap`) :
    python3 bench/mesure_inclusion_trois_etablissements.py generer \\
        --seed 42 --out /tmp/t.jsonl
    dart --packages=.dart_tool/package_config.json bench/run_spans.dart \\
        /tmp/t.jsonl /tmp/spans.jsonl
    python3 bench/mesure_inclusion_trois_etablissements.py score \\
        /tmp/t.jsonl /tmp/spans.jsonl [--avant /tmp/spans_avant.jsonl]
ou, en une commande : `bash bench/mesure_inclusion_trois_etablissements.sh`.
"""

import argparse
import json
import random
import sys
from collections import defaultdict
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import mesure_surmasquage_929 as base  # noqa: E402
from mesure_surmasquage_temoins import (  # noqa: E402
    charge_spans, mots_du_texte, recouvre,
)

NBSP = base.NBSP
TYPES = base.TYPES
CHEMINS = ("defaut", "inclusion")
PRENOMS = ["odile", "jean", "sophie", "marc", "lise"]
NOMS = ["ferrandou", "marcelin", "vauthier", "leprieur", "brasseur"]
N_PAR_FAMILLE = 30  # triples par famille et par casse (>= 20 exigé)

# Fragments d'un établissement. `{t}` type, `{x}`/`{y}` mots courants,
# `{n}` nom d'établissement, `{m}` mot courant après l'insécable, `{p}` nom de
# personne inventé.
FRAGMENTS = {
    "trois_entre_hors_liste": ("le {t} entre {x} et {y}", ("x", "y"), ()),
    "trois_entre_liste": ("le {t} entre {x} et {y}", ("x", "y"), ()),
    "trois_insecable": ("au {t} {n}" + NBSP + "{m}", ("m",), ()),
    "trois_entre_avant_personne": ("{p} vit au {t} entre {x} et {y}",
                                   ("x", "y"), ("p",)),
    "trois_entre_apres_personne": ("le {t} entre {x} et {y}, dr {p}",
                                   ("x", "y"), ("p",)),
}
SOURCE_PAIRES = {
    "trois_entre_hors_liste": "mots_usage_hors_liste",
    "trois_entre_liste": "mots_usage_liste",
    "trois_entre_avant_personne": "mots_usage_hors_liste",
    "trois_entre_apres_personne": "mots_usage_hors_liste",
}


def _fragment(rng, famille):
    gab, vises, perso = FRAGMENTS[famille]
    v = {"t": rng.choice(TYPES)}
    if "{x}" in gab:
        v["x"], v["y"] = rng.choice(base.PAIRES[SOURCE_PAIRES[famille]])
    if "{n}" in gab:
        v["n"] = rng.choice(base.NOMS_ETAB)
        v["m"] = rng.choice(base.MOTS_COURANTS)
    if "{p}" in gab:
        v["p"] = f"{rng.choice(PRENOMS)} {rng.choice(NOMS)}"
    return gab, v, vises, perso


def _compose_fragment(gab, v):
    return base.compose(gab, **v)


def triples(seed):
    """Textes à trois établissements et leurs trois fragments seuls.

    Un fragment seul n'a ni ponctuation finale ni voisin : c'est la référence
    « lu séparément ». Les offsets des mots d'un fragment dans le texte
    entier sont `base_offset + offset` (vérifié par le test)."""
    rng = random.Random(seed * 7919 + 570)
    sortie = []
    for famille in FRAGMENTS:
        for k in range(N_PAR_FAMILLE):
            frags = []
            for _ in range(3):
                frags.append(_fragment(rng, famille))
            # trois types distincts quand la famille le permet
            types = rng.sample(TYPES, 3)
            for f, t in zip(frags, types):
                f[1]["t"] = t
            textes = [_compose_fragment(g, v) for g, v, _, _ in frags]
            joint, deb = "", []
            for i, (tx, _) in enumerate(textes):
                joint += ", " if i else ""
                deb.append(len(joint))
                joint += tx
            joint += "."
            for casse in ("minuscules", "capitales"):
                maj = casse == "capitales"
                conv = (lambda s: s.upper()) if maj else (lambda s: s.lower())
                texte = conv(joint)
                if len(texte) != len(joint):
                    raise ValueError("la casse change la longueur")
                vises, perso, types_pos, parts = [], [], [], []
                for i, ((g, v, vs, ps), (tx, pos)) in enumerate(
                        zip(frags, textes)):
                    o = deb[i]
                    vises += [[o + pos[c][0], o + pos[c][1]] for c in vs]
                    perso += [[o + pos[c][0], o + pos[c][1]] for c in ps]
                    types_pos.append([o + pos["t"][0], o + pos["t"][1]])
                    parts.append({"id": f"{famille}-{k:02d}-{casse}-p{i}",
                                  "base": o, "len": len(tx)})
                ident = f"{famille}-{k:02d}-{casse}"
                sortie.append({
                    "id": ident, "serie": "trois", "famille": famille,
                    "casse": casse, "text": texte, "vises": vises,
                    "perso": perso, "types": types_pos, "parts": parts,
                })
                for i, p in enumerate(parts):
                    sortie.append({
                        "id": p["id"], "serie": "fragment",
                        "famille": famille, "casse": casse,
                        "text": texte[p["base"]:p["base"] + p["len"]],
                        "parent": ident,
                    })
    return sortie


def corpus_complet(seed):
    ancien = [dict(t, serie="p2-566") for t in base.temoins(seed)]
    nouveau = triples(seed)
    for i, t in enumerate(nouveau):
        t["id"] = f"3{i:05d}-{t['id']}"
    ids = {}
    for t in nouveau:
        ids[t["id"].split("-", 1)[1]] = t["id"]
    # les références croisées suivent le renommage
    for t in nouveau:
        if t["serie"] == "trois":
            t["parts"] = [dict(p, id=ids[p["id"]]) for p in t["parts"]]
        else:
            t["parent"] = ids[t["parent"]]
    return ancien + nouveau


def sous_spans(spans, cle):
    """Même structure que `charge_spans`, mais avec les empans de `cle` à la
    place de « defaut » : permet de réutiliser les tableaux de P2-566 tels
    quels."""
    return {i: {"defaut": v[cle]} for i, v in spans.items()}


def tableau_b(corpus, spans):
    """Pour chaque famille et casse de #946 : mots masqués sans règle et avec
    inclusion, puis mots dont le masquage diffère."""
    ancien = [t for t in corpus if t["serie"] == "p2-566"]
    d, i = sous_spans(spans, "defaut"), sous_spans(spans, "inclusion")
    agg, ordre = defaultdict(lambda: defaultdict(int)), []
    for t in ancien:
        cle = (t["famille"], t["casse"])
        if cle not in ordre:
            ordre.append(cle)
        sd = [(e[1], e[2]) for e in d[t["id"]]["defaut"]]
        si = [(e[1], e[2]) for e in i[t["id"]]["defaut"]]
        ty = tuple(t["type"]) if t.get("type") else None
        mots = [m for m in mots_du_texte(t["text"]) if m != ty]
        md = {m for m in mots if recouvre(m, sd)}
        mi = {m for m in mots if recouvre(m, si)}
        a = agg[cle]
        a["mots"] += len(mots)
        a["defaut"] += len(md)
        a["inclusion"] += len(mi)
        a["seulement_inclusion"] += len(mi - md)
        a["seulement_defaut"] += len(md - mi)
        # types d'entités et bornes : une différence d'empan sans différence
        # de mot masqué compte aussi
        a["textes_empans_differents"] += 1 if sorted(d[t["id"]]["defaut"]) != \
            sorted(i[t["id"]]["defaut"]) else 0
        a["textes"] += 1
    lignes = [
        "| Famille | casse | textes | mots (hors type) | masqués sans règle "
        "| masqués inclusion | seulement inclusion | seulement sans règle "
        "| textes à empans différents |",
        "|---|---|---:|---:|---:|---:|---:|---:|---:|",
    ]
    tot = defaultdict(int)
    for cle in ordre:
        a = agg[cle]
        lignes.append(
            f"| {cle[0]} | {cle[1]} | {a['textes']} | {a['mots']} | "
            f"{a['defaut']} | {a['inclusion']} | {a['seulement_inclusion']} "
            f"| {a['seulement_defaut']} | {a['textes_empans_differents']} |")
        for k, v in a.items():
            tot[k] += v
    lignes.append(
        f"| **ensemble** | les deux | {tot['textes']} | {tot['mots']} | "
        f"{tot['defaut']} | {tot['inclusion']} | {tot['seulement_inclusion']}"
        f" | {tot['seulement_defaut']} | {tot['textes_empans_differents']} |")
    return "\n".join(lignes)


def _mots_masques(texte, spans_texte, exclus=()):
    sp = [(e[1], e[2]) for e in spans_texte]
    return {m for m in mots_du_texte(texte)
            if m not in exclus and recouvre(m, sp)}


def calcule_trois(corpus, spans, cle):
    par_id = {t["id"]: t for t in corpus}
    agg, ordre = defaultdict(lambda: defaultdict(int)), []
    for t in corpus:
        if t["serie"] != "trois":
            continue
        c = (t["famille"], t["casse"])
        if c not in ordre:
            ordre.append(c)
        a = agg[c]
        perso = [tuple(p) for p in t["perso"]]
        exclus = {tuple(p) for p in t["types"]}
        # mots sans donnée personnelle : hors type, hors nom inventé
        mots = [m for m in mots_du_texte(t["text"]) if m not in exclus
                and not any(m[0] < p[1] and p[0] < m[1] for p in perso)]
        sp = spans[t["id"]][cle]
        msp = [(e[1], e[2]) for e in sp]
        masques = {m for m in mots if recouvre(m, msp)}
        seuls = set()
        for p in t["parts"]:
            frag = par_id[p["id"]]
            spf = spans[p["id"]][cle]
            for (d, f) in _mots_masques(frag["text"], spf):
                seuls.add((d + p["base"], f + p["base"]))
        seuls = {m for m in seuls if m in set(mots)}
        a["textes"] += 1
        a["mots"] += len(mots)
        a["masques_entier"] += len(masques)
        a["masques_fragments"] += len(seuls)
        a["gagnes"] += len(masques - seuls)
        a["perdus"] += len(seuls - masques)
        a["textes_perdus"] += 1 if (seuls - masques) else 0
        a["types_masques"] += sum(1 for p in exclus if recouvre(p, msp))
        a["types"] += len(exclus)
        for d, f in t["vises"]:
            a["vises"] += 1
            a["vises_masques"] += 1 if recouvre((d, f), msp) else 0
        for d, f in t["perso"]:
            a["perso"] += 1
            a["perso_clair"] += 0 if recouvre((d, f), msp) else 1
            # nom entier visible : aucun caractère du nom n'est couvert
            a["perso_clair_partiel"] += 0 if all(
                recouvre((k, k + 1), msp) for k in range(d, f)
                if t["text"][k] != " ") else 1
    return agg, ordre


def tableau_c(corpus, spans):
    lignes = [
        "| Famille | casse | chemin | textes | mots (hors type, hors nom) "
        "| masqués texte entier | masqués fragments seuls | gagnés par la "
        "proximité | **perdus** (textes) | types masqués | noms inventés "
        "visibles en entier | noms avec au moins un caractère en clair |",
        "|---|---|---|---:|---:|---:|---:|---:|---|---:|---:|---:|",
    ]
    for cle in CHEMINS:
        agg, ordre = calcule_trois(corpus, spans, cle)
        tot = defaultdict(int)
        for c in ordre:
            a = agg[c]
            lignes.append(_ligne_c(c[0], c[1], cle, a))
            for k, v in a.items():
                tot[k] += v
        lignes.append(_ligne_c("**ensemble**", "les deux", cle, tot))
    return "\n".join(lignes)


def _ligne_c(famille, casse, cle, a):
    perso = f"{a['perso_clair']}/{a['perso']}" if a["perso"] else "—"
    part = (f"{a['perso_clair_partiel']}/{a['perso']}" if a["perso"] else "—")
    return (f"| {famille} | {casse} | {cle} | {a['textes']} | {a['mots']} | "
            f"{a['masques_entier']} | {a['masques_fragments']} | "
            f"{a['gagnes']} | {a['perdus']} ({a['textes_perdus']}) | "
            f"{a['types_masques']}/{a['types']} | {perso} | {part} |")


def tableau_d(corpus, spans, partage):
    """Dossier partagé (fragments puis texte entier dans le même
    `Dossier(regle: inclusion)`) contre un dossier neuf par texte : documents
    dont les empans diffèrent, mots masqués en plus et en moins. « Moins » est
    le chiffre dangereux : un état de dossier ne doit jamais démasquer."""
    agg, ordre = defaultdict(lambda: defaultdict(int)), []
    for t in corpus:
        if t["id"] not in partage:
            continue
        c = (t["famille"], t["casse"])
        if c not in ordre:
            ordre.append(c)
        a = agg[c]
        neuf = spans[t["id"]]["inclusion"]
        part = partage[t["id"]]["partage"]
        mn = _mots_masques(t["text"], neuf)
        mp = _mots_masques(t["text"], part)
        a["documents"] += 1
        a["differents"] += 1 if sorted(neuf) != sorted(part) else 0
        a["plus"] += len(mp - mn)
        a["moins"] += len(mn - mp)
        a["documents_moins"] += 1 if (mn - mp) else 0
    lignes = [
        "| Famille | casse | documents (3 fragments + texte entier) | "
        "empans différents | mots masqués en plus | **mots masqués en moins** "
        "(documents) |",
        "|---|---|---:|---:|---:|---|",
    ]
    tot = defaultdict(int)
    for c in ordre:
        a = agg[c]
        lignes.append(f"| {c[0]} | {c[1]} | {a['documents']} | "
                      f"{a['differents']} | {a['plus']} | {a['moins']} "
                      f"({a['documents_moins']}) |")
        for k, v in a.items():
            tot[k] += v
    lignes.append(f"| **ensemble** | les deux | {tot['documents']} | "
                  f"{tot['differents']} | {tot['plus']} | {tot['moins']} "
                  f"({tot['documents_moins']}) |")
    return "\n".join(lignes)


def cmd_generer(args):
    corpus = corpus_complet(args.seed)
    with open(args.out, "w", encoding="utf-8") as f:
        for t in corpus:
            f.write(json.dumps(t, ensure_ascii=False) + "\n")
    print(f"{len(corpus)} témoins écrits dans {args.out} (graine {args.seed})",
          file=sys.stderr)


def cmd_score(args):
    corpus = [json.loads(ligne) for ligne in
              open(args.corpus, encoding="utf-8") if ligne.strip()]
    spans = charge_spans(args.spans)
    manquants = [t["id"] for t in corpus if t["id"] not in spans]
    if manquants:
        print(f"ÉCHEC : {len(manquants)} témoins sans résultat",
              file=sys.stderr)
        return 1
    ancien = [t for t in corpus if t["serie"] == "p2-566"]
    if args.avant:
        avant = charge_spans(args.avant)
        print("### Tableau A : part de #929 sous `Dossier(regle: inclusion)`"
              " (arbre mesuré contre le parent de la fusion, mêmes témoins)\n")
        print(base.tableau_attribution(ancien, sous_spans(spans, "inclusion"),
                                       sous_spans(avant, "inclusion")))
        print("\n### Tableau A bis : même tableau sans option (contrôle, "
              "doit redonner le tableau 2 de #946)\n")
        print(base.tableau_attribution(ancien, sous_spans(spans, "defaut"),
                                       sous_spans(avant, "defaut")))
    print("\n### Tableau B : sans règle contre `inclusion`, arbre mesuré\n")
    print(tableau_b(corpus, spans))
    print("\n### Tableau C : textes à trois établissements, arbre mesuré\n")
    print(tableau_c(corpus, spans))
    if args.avant:
        print("\n### Tableau C avant #929 (parent de la fusion)\n")
        print(tableau_c(corpus, avant))
    if args.partage:
        print("\n### Tableau D : dossier partagé contre dossier neuf "
              "(`inclusion`, arbre mesuré)\n")
        print(tableau_d(corpus, spans, charge_spans(args.partage)))
    return 0


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    sub = ap.add_subparsers(dest="cmd", required=True)
    g = sub.add_parser("generer")
    g.add_argument("--seed", type=int, default=42)
    g.add_argument("--out", required=True)
    g.set_defaults(fn=cmd_generer)
    s = sub.add_parser("score")
    s.add_argument("corpus")
    s.add_argument("spans")
    s.add_argument("--avant", help="empans du parent de #929 (même corpus)")
    s.add_argument("--partage", help="empans `run_spans_dossier_partage.dart`")
    s.set_defaults(fn=cmd_score)
    args = ap.parse_args()
    return args.fn(args) or 0


if __name__ == "__main__":
    sys.exit(main())
