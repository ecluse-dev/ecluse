#!/usr/bin/env python3
"""Tableau de coût des PDF sains entre deux révisions (P2-547).

Lit deux fichiers TSV produits par `mesure_cout_pdf.dart` (une ligne par
PDF : nom, verdict, ms, Mo), l'un pour la référence (`main` avant P2-502),
l'autre pour la révision mesurée (`main` à jour), et écrit un tableau
Markdown, puis la liste des écarts au critère de la décision 100 :

- **dépassement** : lu des deux côtés, et plus de 2 × la référence ET plus
  de 300 ms de plus (le critère est tenu si l'une des deux bornes l'est) ;
- **refus motivé** : lu sur la référence, refusé avec un code sur la
  révision (écart toléré s'il est listé, règle 4) ;
- **verdict changé** autrement (refus des deux côtés avec des codes
  différents, ou lu sur la révision et refusé sur la référence) ;
- **mesure manquante** : un PDF absent de l'un des deux fichiers, ou une
  ligne illisible (délai, plantage) — jamais compté comme « tenu ».

Sortie : des noms de fichiers synthétiques et des nombres, jamais de texte.

Usage :
    python3 bench/cout_pdf_sains.py REFERENCE.tsv REVISION.tsv
Code de sortie : 0 aucun écart, 1 au moins un écart listé, 2 entrée vide.
"""

import sys

FACTEUR = 2.0
MARGE_MS = 300.0


def lire(chemin):
    """{nom: (verdict, ms, mo)} ; une ligne illisible donne
    (verdict brut, None, None)."""
    out = {}
    with open(chemin, encoding="utf-8") as f:
        for ligne in f:
            ligne = ligne.rstrip("\n")
            if not ligne:
                continue
            champs = ligne.split("\t")
            nom = champs[0]
            try:
                out[nom] = (champs[1], float(champs[2]), float(champs[3]))
            except (IndexError, ValueError):
                out[nom] = (champs[1] if len(champs) > 1 else "illisible",
                            None, None)
    return out


def juger(ref, rev):
    """Classe d'un PDF : 'tenu', 'depassement', 'refus_motive',
    'verdict_change' ou 'manquant'."""
    if ref is None or rev is None or ref[1] is None or rev[1] is None:
        return "manquant"
    (v0, ms0, _), (v1, ms1, _) = ref, rev
    if v0 == "lu" and v1 == "lu":
        if ms1 <= FACTEUR * ms0 or ms1 <= ms0 + MARGE_MS:
            return "tenu"
        return "depassement"
    if v0 == "lu" and v1.startswith("refus:"):
        return "refus_motive"
    if v0 == v1:
        return "tenu"
    return "verdict_change"


def tableau(refs, revs):
    noms = sorted(set(refs) | set(revs))
    lignes = [
        "| PDF | Référence | ms | Mo | Révision | ms | Mo | Rapport | Classe |",
        "|---|---|---|---|---|---|---|---|---|",
    ]
    ecarts = []
    for nom in noms:
        a, b = refs.get(nom), revs.get(nom)
        classe = juger(a, b)
        if classe != "tenu":
            ecarts.append((nom, classe))

        def cel(m):
            if m is None:
                return ["absent", "", ""]
            v, ms, mo = m
            return [v, "" if ms is None else "%.1f" % ms,
                    "" if mo is None else "%.0f" % mo]

        rapport = ""
        if a and b and a[1] and b[1] is not None:
            rapport = "%.2f" % (b[1] / a[1])
        lignes.append("| %s | %s | %s | %s |" % (
            nom, " | ".join(cel(a)), " | ".join(cel(b)) + " | " + rapport,
            classe))
    return "\n".join(lignes), ecarts


def main(argv):
    if len(argv) != 3:
        print(__doc__)
        return 2
    refs, revs = lire(argv[1]), lire(argv[2])
    if not refs or not revs:
        print("ÉCHEC : fichier de mesure vide")
        return 2
    texte, ecarts = tableau(refs, revs)
    print(texte)
    print()
    if not ecarts:
        print("Aucun écart au critère de la décision 100 (%d PDF)." % len(
            set(refs) | set(revs)))
        return 0
    print("Écarts (%d) :" % len(ecarts))
    for nom, classe in ecarts:
        print("- %s : %s" % (nom, classe))
    return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv))
