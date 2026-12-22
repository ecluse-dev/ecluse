#!/usr/bin/env python3
"""Vérifie les liens relatifs et les ancres de titres des fichiers Markdown.

Aucun appel réseau : les adresses web sont comptées puis ignorées. Les blocs
et les spans de code sont masqués avant l'analyse, car un exemple de syntaxe
dans du code n'est pas un lien à suivre. Seuls les liens inline
`[texte](cible)` sont examinés ; les liens de référence ne sont pas traités.
"""

from pathlib import Path
import re
import sys
import unicodedata

TITRE = re.compile(r"^ {0,3}(#{1,6})(?:[ \t]+|$)(.*?)[ \t]*$")
CLOTURE = re.compile(r"^ {0,3}(`{3,}|~{3,})")
LIEN = re.compile(
    r"!?\[[^\]]*\]\(\s*(<[^>]+>|[^\s)]+)(?:\s+[\"'][^\"']*[\"'])?\s*\)"
)
PROTOCULES = ("http://", "https://", "mailto:")


def fichiers_markdown(racine):
    """Renvoie les fichiers .md suivis, triés, hors .git."""
    return sorted(
        p for p in racine.rglob("*.md") if ".git" not in p.parts and p.is_file()
    )


def lignes_utilisables(lignes):
    """Itère sur (numéro, ligne) en sautant les blocs de code fencés."""
    fence = None
    for numero, ligne in enumerate(lignes, 1):
        ouverture = CLOTURE.match(ligne)
        if ouverture:
            marqueur = ouverture.group(1)
            if fence is None:
                fence = marqueur[0], len(marqueur)
            elif marqueur[0] == fence[0] and len(marqueur) >= fence[1]:
                fence = None
            continue
        if fence is None:
            yield numero, ligne


def paragraphes(lignes):
    """Regroupe les lignes utilisables consécutives en paragraphes."""
    groupe = []
    dernier = None
    for numero, ligne in lignes:
        if not ligne.strip() or (dernier is not None and numero != dernier + 1):
            if groupe:
                yield groupe
                groupe = []
        if ligne.strip():
            groupe.append((numero, ligne))
        dernier = numero
    if groupe:
        yield groupe


def masquer_code_paragraphe(lignes):
    """Masque les spans de code d'un paragraphe en appariant les runs de `.

    Un span ne peut se fermer que par un run de même longueur, et un run sans
    fermeture reste du texte littéral (règle CommonMark). Traiter le paragraphe
    entier permet les spans sur plusieurs lignes sans décaler les colonnes.
    """
    texte = "\n".join(lignes)
    runs = list(re.finditer(r"`+", texte))
    morceaux = []
    pos = 0
    i = 0
    while i < len(runs):
        longueur = len(runs[i].group())
        fermeture = next(
            (j for j in range(i + 1, len(runs)) if len(runs[j].group()) == longueur),
            None,
        )
        if fermeture is None:
            i += 1
            continue
        debut, fin = runs[i].end(), runs[fermeture].start()
        morceaux.append(texte[pos:debut])
        morceaux.append(
            "".join("\n" if car == "\n" else " " for car in texte[debut:fin])
        )
        pos = fin
        i = fermeture + 1
    morceaux.append(texte[pos:])
    return "".join(morceaux).split("\n")


def nettoyer_titre(titre):
    """Retire la mise en forme Markdown d'un titre sans altérer les identifiants.

    Les soulignements sont conservés : `ecluse_ingest` et `texte_taille_nulle`
    sont des noms de code, pas une mise en italique.
    """
    titre = re.sub(r"<\S[^>]*>", "", titre)
    titre = re.sub(r"`([^`]*)`", r"\1", titre)
    titre = re.sub(r"!?\[([^\]]*)\]\([^)]*\)", r"\1", titre)
    titre = titre.replace("\\", "")
    return re.sub(r"[*~]", "", titre)


def slug_ancre(titre):
    """Calcule l'ancre générée par GitHub pour un titre ATX."""
    texte = nettoyer_titre(titre).strip().lower()
    texte = re.sub(r"\s", "-", texte)
    return "".join(
        car for car in texte
        if unicodedata.category(car)[0] in "LMN" or car in "_-"
    )


def indexer_ancres(fichiers):
    """Associe à chaque fichier ses ancres, avec le suffixe des doublons."""
    index = {}
    for chemin in fichiers:
        comptes = {}
        ancres = {}
        lignes = chemin.read_text(encoding="utf-8", errors="replace").splitlines()
        for _, ligne in lignes_utilisables(lignes):
            correspondance = TITRE.match(ligne)
            if not correspondance:
                continue
            texte = re.sub(r"[ \t]+#+[ \t]*$", "", correspondance.group(2))
            base = slug_ancre(texte)
            if not base:
                continue
            compte = comptes.get(base, 0)
            comptes[base] = compte + 1
            cle = base if compte == 0 else f"{base}-{compte}"
            ancres.setdefault(cle, texte)
        index[chemin.resolve()] = ancres
    return index


def verifier(racine):
    """Vérifie les liens relatifs et les ancres ; renvoie (vérifiés, ignorés, cassés)."""
    fichiers = fichiers_markdown(racine)
    ancres = indexer_ancres(fichiers)
    verifies = 0
    ignores = 0
    casses = []
    for chemin in fichiers:
        lignes = chemin.read_text(encoding="utf-8", errors="replace").splitlines()
        for groupe in paragraphes(lignes_utilisables(lignes)):
            numeros = [numero for numero, _ in groupe]
            textes = masquer_code_paragraphe([ligne for _, ligne in groupe])
            for numero, ligne in zip(numeros, textes):
                for correspondance in LIEN.finditer(ligne):
                    cible = correspondance.group(1).strip("<>")
                    if cible.startswith(PROTOCULES):
                        ignores += 1
                        continue
                    verifies += 1
                    chemin_relatif, _, ancre = cible.partition("#")
                    cible_resolue = (
                        (chemin.parent / chemin_relatif).resolve()
                        if chemin_relatif
                        else chemin.resolve()
                    )
                    if not cible_resolue.exists():
                        motif = "fichier absent"
                    elif ancre and ancre not in ancres.get(cible_resolue, {}):
                        motif = "ancre absente"
                    else:
                        continue
                    casses.append(
                        (chemin.relative_to(racine).as_posix(), numero, cible, motif)
                    )
    return verifies, ignores, casses


def main():
    racine = Path(__file__).resolve().parent.parent
    verifies, ignores, casses = verifier(racine)
    print(f"vérifiés : {verifies}")
    print(f"ignorés (adresses web) : {ignores}")
    print(f"cassés : {len(casses)}")
    for chemin, numero, cible, motif in casses:
        print(f"{chemin}:{numero}\t{cible}\t{motif}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
