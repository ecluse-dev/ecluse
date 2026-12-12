#!/usr/bin/env python3
"""Mesure P2-608 : mots d'usage hors liste derrière « établissement ».

Depuis #973 (P2-585, décision 124), « établissement » en minuscules est lu
comme un type et le mot capitalisé qui suit est masqué. Un filtre écarte des
listes fermées de mots d'usage ; un mot d'usage **absent** de ces listes reste
masqué à tort (sur-masquage accepté, LIMITES.md, ligne EM1). Ce script chiffre
ce sur-masquage sur 30 mots d'usage hors liste, dans deux cadres : « Un
établissement X » et « L'établissement X ».

La batterie de #973 (30 mots, écrite par l'agent B) n'a jamais été versionnée :
ces 30 mots sont **une batterie nouvelle** écrite pour P2-608, dont 8 mots
(Moderne, Commun, Expert, Demandeur, Payeur, Mixte, Visé, Retenu) sont cités
dans la sonde de #984. Ce n'est pas la même batterie : ne pas comparer
terme à terme avec le « 17/30 » de #973.

Chemin mesuré : `Ecluse.redact` sans option (ce que reçoit le LLM), via
`bench/run_spans.dart` (colonne `defaut`). Aucune ligne de `lib/` n'est lue ni
modifiée. Données synthétiques ; aucune valeur d'un texte n'est imprimée, sauf
le mot d'usage de la batterie (public, écrit ici).

Faux positif (FP) = le mot d'usage est recouvert, en tout ou partie, par une
entité. Témoins « nom » : 10 noms d'établissement inventés dans les mêmes
cadres ; ils doivent être masqués (gain de #973), le taux de masquage est donné.

Usage (racine du dépôt, après `melos bootstrap`) :
    bash bench/mesure_usage_hors_liste_etablissement.sh [graine]
"""
import argparse
import json
import math
import random
import sys

MOTS = [
    "Candidat", "Tuteur", "Fournisseur", "Hébergeur", "Financeur",
    "Mutualiste", "Urbain", "Vétuste", "Autonome", "Gratuit",
    "Complet", "Libre", "Bénévole", "Employeur", "Recruteur",
    "Porteur", "Promoteur", "Bailleur", "Moderne", "Commun",
    "Expert", "Demandeur", "Payeur", "Mixte", "Visé",
    "Retenu", "Neutre", "Discret", "Léger", "Modeste",
]

NOMS = [
    "Les Tilleuls", "Clos Mirabelle", "La Combelune", "Les Hirondelles",
    "Le Pré Vert", "Val Fleuri", "La Brindille", "Les Alizés",
    "Bel Horizon", "Les Marronniers",
]

CADRES = {
    "un": "Un établissement {X} {fin}",
    "defini": "L'établissement {X} {fin}",
}

FINS = [
    "doit déclarer ses effectifs.",
    "ferme ses portes le lundi.",
    "a été cité dans le rapport.",
]

# Terminaisons des filtres de lib/ (copie documentée : si lib/ change, le test
# `test_mots_hors_liste` doit être relu, il ne les lit pas dans lib/).
FIN_ADJECTIF = ("aire", "aires", "al", "ale", "ales", "ique", "iques", "if",
                "ive", "ifs", "ives", "oire", "oires", "ien", "ienne",
                "iens", "iennes", "eux", "euse")
FIN_PARTICIPE = ("é", "ée", "és", "ées", "ant", "ants", "ent", "ents", "el",
                 "els")


def sans_accents(s):
    import unicodedata
    return "".join(c for c in unicodedata.normalize("NFD", s.lower())
                   if unicodedata.category(c) != "Mn")


def corpus(seed):
    rnd = random.Random(seed)
    out = []
    for groupe, mots in (("usage", MOTS), ("nom", NOMS)):
        for cadre, gabarit in CADRES.items():
            for i, x in enumerate(mots):
                fin = rnd.choice(FINS)
                texte = gabarit.format(X=x, fin=fin)
                d = texte.index(x)
                out.append({"id": f"{groupe}-{cadre}-{i:02d}",
                            "groupe": groupe, "cadre": cadre,
                            "mot": x, "text": texte, "vise": [d, d + len(x)]})
    return out


def wilson(k, n, z=1.96):
    if n == 0:
        return (0.0, 0.0)
    p = k / n
    d = 1 + z * z / n
    c = (p + z * z / (2 * n)) / d
    m = z * math.sqrt(p * (1 - p) / n + z * z / (4 * n * n)) / d
    return (max(0.0, c - m), min(1.0, c + m))


def masque(t, spans):
    d, f = t["vise"]
    return any(s[1] < f and s[2] > d for s in spans)


def score(textes, spans):
    lignes = []
    mots_masques = {}
    for groupe in ("usage", "nom"):
        for cadre in CADRES:
            ts = [t for t in textes
                  if t["groupe"] == groupe and t["cadre"] == cadre]
            k = 0
            for t in ts:
                if masque(t, spans[t["id"]]["defaut"]):
                    k += 1
                    if groupe == "usage":
                        mots_masques.setdefault(cadre, []).append(t["mot"])
            lo, hi = wilson(k, len(ts))
            lignes.append((groupe, cadre, k, len(ts), lo, hi))
    return lignes, mots_masques


def rapport(textes, spans):
    lignes, mots = score(textes, spans)
    out = ["## Mots d'usage hors liste derrière « établissement » "
           "(P2-608) : Ecluse.redact sans option (chemin du produit)",
           "groupe / cadre : masqués / textes (Wilson 95 %)"]
    for g, c, k, n, lo, hi in lignes:
        etiq = ("mot d'usage masqué (FP)" if g == "usage"
                else "nom d'établissement masqué (gain)")
        out.append(f"  {etiq} / {c} : {k} / {n} = {100 * k / n:.1f} % "
                   f"({100 * lo:.1f} à {100 * hi:.1f})")
    for c in CADRES:
        out.append(f"  mots d'usage masqués / {c} : "
                   f"{', '.join(sorted(mots.get(c, []))) or 'aucun'}")
    return "\n".join(out)


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    sp = ap.add_subparsers(dest="cmd", required=True)
    g = sp.add_parser("generer")
    g.add_argument("--seed", type=int, default=42)
    g.add_argument("--out", required=True)
    s = sp.add_parser("score")
    s.add_argument("corpus")
    s.add_argument("spans")
    a = ap.parse_args()
    if a.cmd == "generer":
        with open(a.out, "w", encoding="utf-8") as f:
            for t in corpus(a.seed):
                f.write(json.dumps(t, ensure_ascii=False) + "\n")
    else:
        textes = [json.loads(l) for l in open(a.corpus, encoding="utf-8")
                  if l.strip()]
        spans = {}
        for l in open(a.spans, encoding="utf-8"):
            if l.strip():
                r = json.loads(l)
                spans[r["id"]] = r
        print(rapport(textes, spans))


if __name__ == "__main__":
    sys.exit(main())
