#!/usr/bin/env python3
"""P2-1054 : second nom en capitales derrière « NÉE », « SON FILS », « SA SŒUR »…

200 noms (100 simples, 100 à particule ou à élision) × 10 tournures, tout en
capitales. Patronymes fréquents (publics) et patronymes inventés ; aucune
personne réelle. Aucun tirage, donc aucune graine.

    python3 bench/generate_corpus_second_nom_capitales.py --out corpus.jsonl
    dart --packages=.dart_tool/package_config.json \\
        bench/run_spans.dart corpus.jsonl predictions.jsonl
    python3 bench/generate_corpus_second_nom_capitales.py \\
        --compte corpus.jsonl predictions.jsonl

`--compte` compte les noms dont au moins une lettre reste en clair dans ce que
reçoit le LLM (`Ecluse.redact`).
"""

import argparse
import json
import sys

FREQUENTS = """MARTIN BERNARD THOMAS PETIT ROBERT RICHARD DURAND DUBOIS MOREAU
LAURENT SIMON MICHEL LEFEBVRE LEROY ROUX DAVID BERTRAND MOREL FOURNIER GIRARD
BONNET DUPONT LAMBERT FONTAINE ROUSSEAU VINCENT MULLER LEFEVRE FAURE ANDRE
MERCIER BLANC GUERIN BOYER GARNIER CHEVALIER FRANCOIS LEGRAND GAUTHIER
GARCIA""".split()

_DEBUTS = ("QUORV", "ZAVR", "BREL", "DROUV", "VERDEL", "MASSIGN")
_FINS = ("AUX", "ILLEC", "ARD", "ONNET", "IER", "ANDIN", "OUARN", "ETTE",
         "OLLE", "UCHET")
INVENTES = [d + f for d in _DEBUTS for f in _FINS]

SIMPLES = FREQUENTS + INVENTES

_PARTICULES = ["LE GOFF", "LE ROUX", "LE BLANC", "LE BRIS", "LE CORRE",
               "D'ARCY", "D'HARCOURT", "L'HERMITE", "L'HELGOUALCH",
               "DE LA TOUR", "DU BOIS", "VAN DAMME", "VAN DER BERG", "BEN ALI",
               "EL AMRANI", "DA SILVA", "DI MARCO", "DE SOUZA", "DES ROSIERS",
               "LA FONTAINE"]
_PREFIXES = ("LE ", "DE ", "D'", "L'")
A_PARTICULE = _PARTICULES + [
    p + n for p in _PREFIXES for n in INVENTES[:20]]

NOMS = SIMPLES + A_PARTICULE

# Le nom n'est pas toujours le dernier mot : suites courantes, mesurées à part
# (`--suites`), sur les six tournures de parenté.
SUITES = ("PASSE", "APPELLE DEMAIN", "ET REPART", ", MERCI", "À 15 H",
          "SOUHAITE UN APPEL", "DOIT SIGNER", "MENUISIER")

TOURNURES = (
    "MME VERDELLET ODILE NÉE {}",
    "MR VERDELLET JEAN NÉ {}",
    "MME VERDELLET ODILE ÉPOUSE {}",
    "MME VERDELLET ODILE VEUVE {}",
    "DEMANDE SON FILS {}",
    "APPELLE SA FILLE {}",
    "APPELLE SA SŒUR {}",
    "VOIT SON FRÈRE {}",
    "ATTEND SON MARI {}",
    "RÉCLAME SA FEMME {}",
)


def documents(suites=False):
    docs = []
    for t in TOURNURES[4:] if suites else TOURNURES:
        for i, n in enumerate(NOMS):
            texte = t.format(n)
            etiquette = t.replace(" {}", "")
            nom = [len(texte) - len(n), len(texte)]
            if suites:
                suite = SUITES[i % len(SUITES)]
                texte += suite if suite.startswith(",") else " " + suite
                etiquette = "suite " + suite
            docs.append({"id": len(docs), "tournure": etiquette,
                         "text": texte, "nom": nom})
    return docs


def compte(docs, predictions):
    """Noms dont au moins une lettre reste en clair, par tournure."""
    res = {}
    for d in docs:
        debut, fin = d["nom"]
        couverts = {i for _, a, b in predictions[d["id"]]
                    for i in range(a, b)}
        clair = any(d["text"][i].isalpha() and i not in couverts
                    for i in range(debut, fin))
        c = res.setdefault(d["tournure"], [0, 0])
        c[0] += clair
        c[1] += 1
    return res


def _jsonl(chemin):
    with open(chemin, encoding="utf-8", newline="") as f:
        return [json.loads(x) for x in f.read().split("\n") if x.strip()]


def main(argv=None):
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("--out")
    p.add_argument("--suites", action="store_true")
    p.add_argument("--compte", nargs=2, metavar=("CORPUS", "PREDICTIONS"))
    a = p.parse_args(argv)
    if a.compte:
        preds = {d["id"]: d["defaut"] for d in _jsonl(a.compte[1])}
        res = compte(_jsonl(a.compte[0]), preds)
        for t, (clair, total) in res.items():
            print(f"{t} : {clair} / {total} en clair")
        clair = sum(c for c, _ in res.values())
        total = sum(n for _, n in res.values())
        print(f"ensemble : {clair} / {total} en clair "
              f"({100 * clair / total:.1f} %)")
    elif a.out:
        with open(a.out, "w", encoding="utf-8") as f:
            for d in documents(a.suites):
                f.write(json.dumps(d, ensure_ascii=False) + "\n")
    else:
        p.error("--out ou --compte")
    return 0


if __name__ == "__main__":
    sys.exit(main())
