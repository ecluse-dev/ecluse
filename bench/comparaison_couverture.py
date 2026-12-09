#!/usr/bin/env python3
"""Compare deux rejeux d'un meme corpus, document par document (P2-352).

Contrat d'une correction qui ne doit rien decouvrir : un document est
« moins masque » si un caractere non blanc masque (sous une detection de
n'importe quel type) par le rejeu AVANT ne l'est plus APRES. Il est « plus
masque » dans le cas inverse. Les documents refuses (`refuse`) sont comptes a
part. N'imprime que des comptes et des identifiants de document, jamais un
texte.

Chemin mesure : les predictions de `run_redact_bench.dart` (donc
`Ecluse.redact`). Usage :
    python3 comparaison_couverture.py avant.jsonl apres.jsonl corpus.jsonl
ou, pour deux arbres de rejeu :
    python3 comparaison_couverture.py --arbres RACINE_AVANT RACINE_APRES
L'option `--liste` (P2-486), placee en tete, ajoute apres chaque ligne de jeu
la liste COMPLETE des identifiants moins / plus masques (la sortie par defaut
n'en montre que dix) ; toujours des identifiants, jamais un texte.
(tous les `pred_*.jsonl` de `flou/`, `qi/`, `dossiers/`, `patho/`,
`transcrit/` presents des deux cotes, avec le corpus du meme nom).
"""

import glob
import json
import os
import sys


def lit(chemin):
    with open(chemin, encoding="utf-8") as f:
        return [json.loads(ligne) for ligne in f if ligne.strip()]


def couverts(doc, pred):
    texte = doc["text"]
    c = set()
    for p in pred.get("entities", []):
        c.update(i for i in range(p["start"], p["end"])
                 if 0 <= i < len(texte) and not texte[i].isspace())
    return c


def compare(corpus, avant, apres):
    """Rend (moins masques, plus masques, identiques, refus), ids a l'appui."""
    a = {d["id"]: d for d in avant}
    b = {d["id"]: d for d in apres}
    moins, plus, egal, refus = [], [], 0, 0
    for doc in corpus:
        i = doc["id"]
        pa, pb = a.get(i, {"entities": []}), b.get(i, {"entities": []})
        if pa.get("refuse") or pb.get("refuse"):
            refus += 1
            continue
        ca, cb = couverts(doc, pa), couverts(doc, pb)
        if ca - cb:
            moins.append(i)
        elif cb - ca:
            plus.append(i)
        else:
            egal += 1
    return moins, plus, egal, refus


def corpus_de(racine, chemin_pred):
    dossier = os.path.dirname(chemin_pred)
    nom = os.path.basename(chemin_pred).replace("pred_", "corpus_flou_", 1)
    candidats = [os.path.join(dossier, nom),
                 os.path.join(dossier, os.path.basename(chemin_pred).replace(
                     "pred_", "corpus_", 1))]
    return next((c for c in candidats if os.path.exists(c)), None)


def ligne_liste(etiquette, moins, plus):
    """Liste complete des identifiants (option --liste) : jamais un texte."""
    return (f"  {etiquette} liste moins masqués : "
            f"{' '.join(str(i) for i in moins) or '-'} ; plus masqués : "
            f"{' '.join(str(i) for i in plus) or '-'}")


def main(argv):
    liste = argv[:1] == ["--liste"]
    if liste:
        argv = argv[1:]
    if argv[:1] == ["--arbres"] and len(argv) == 3:
        av, ap = argv[1], argv[2]
        total = [0, 0, 0, 0]
        for dossier in ("flou", "qi", "dossiers", "patho", "transcrit"):
            for chemin in sorted(glob.glob(f"{av}/bench/{dossier}/pred_*.jsonl")):
                autre = chemin.replace(av, ap, 1)
                corpus = corpus_de(av, chemin)
                if not os.path.exists(autre) or corpus is None:
                    continue
                m, p, e, r = compare(lit(corpus), lit(chemin), lit(autre))
                for k, v in enumerate((len(m), len(p), e, r)):
                    total[k] += v
                if m or p:
                    print(f"{dossier}/{os.path.basename(chemin)} : "
                          f"{len(m)} moins masqués {m[:10]}, {len(p)} plus "
                          f"masqués {p[:10]}")
                    if liste:
                        print(ligne_liste(
                            f"{dossier}/{os.path.basename(chemin)}", m, p))
        print(f"TOTAL : {total[0]} documents moins masqués, {total[1]} plus "
              f"masqués, {total[2]} identiques, {total[3]} refus")
        return 1 if total[0] else 0
    if len(argv) == 3:
        m, p, e, r = compare(lit(argv[2]), lit(argv[0]), lit(argv[1]))
        print(f"{len(m)} documents moins masqués {m[:10]}, {len(p)} plus "
              f"masqués {p[:10]}, {e} identiques, {r} refus")
        if liste:
            print(ligne_liste("jeu", m, p))
        return 1 if m else 0
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
