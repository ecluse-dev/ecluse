#!/usr/bin/env python3
"""Score de P2-830 : noms en clair dans la phrase qui cite le nom seul.

Entrées : le manifeste de `generate_corpus_nom_en_tete.py` et la sortie de
`run_nom_en_tete.dart`. Pour chaque cellule (origine, format, phrase) et chaque
réglage (`sans_dossier`, `avec_dossier`) : nombre de documents, de documents
dont la mention d'origine est masquée, et de noms en clair dans la phrase
(dont : documents dont la mention d'origine est masquée). Imprime des comptes,
jamais un texte.

Usage : python3 bench/score_nom_en_tete.py manifeste.jsonl sortie.jsonl
"""
import collections
import json
import sys


def main():
    man = [json.loads(l) for l in open(sys.argv[1], encoding="utf-8")]
    sor = {}
    for l in open(sys.argv[2], encoding="utf-8"):
        d = json.loads(l)
        sor[d["id"]] = d
    stats = collections.defaultdict(lambda: [0, 0, 0, 0, 0])
    for m in man:
        s = sor.get(m["id"])
        if s is None or "refus" in s:
            print("REFUS ou absent :", m["id"], (s or {}).get("refus"))
            continue
        for reglage in ("sans_dossier", "avec_dossier"):
            texte = s[reglage]
            lignes = texte.rstrip("\n").split("\n")
            derniere = next(l for l in reversed(lignes) if l.strip())
            avant = "\n".join(lignes[:-1])
            clair = m["nom"] in derniere
            masquee = m["origine"] == "aucune" or m["nom"] not in avant
            c = stats[(m["origine"], m["format"], m["phrase"], reglage)]
            c[0] += 1
            c[1] += masquee
            c[2] += clair
            c[3] += clair and masquee
            c[4] += (not masquee)
    print("origine | format | phrase | réglage | docs | origine masquée | "
          "nom en clair dans la phrase | dont origine masquée")
    for k in sorted(stats):
        n, mq, cl, clm, _ = stats[k]
        print(" | ".join(k), "|", n, "|", mq, "|", cl, f"({100*cl/n:.1f} %)",
              "|", clm)


if __name__ == "__main__":
    main()
