#!/usr/bin/env python3
"""Vérifie les liens relatifs et les ancres de titres des fichiers .md du dépôt (P2-888).

Usage : python3 bench/liens_md.py

Aucun appel réseau : les adresses web sont comptées puis ignorées. Le script
rapporte les liens relatifs vérifiés et le tableau de ceux qui sont cassés,
sans corriger aucun fichier.
"""

import re
import sys
from dataclasses import dataclass
from pathlib import Path
from urllib.parse import unquote

RACINE = Path(__file__).resolve().parent.parent

_FENCE = re.compile(r"^\s{0,3}(`{3,}|~{3,})")
_TITRE = re.compile(r"^\s{0,3}#{1,6}(?:\s+(.*?))?\s*$")
_CODE = re.compile(r"`+[^`\n]*`+")
_COMMENTAIRE = re.compile(r"<!--.*?-->")
_LIEN = re.compile(
    r"!?\[(?:[^\[\]]|\[[^\]]*\])*\]\(\s*(?P<cible><[^>]+>|[^\s)]+)"
    r"(?:\s+(?:\"[^\"]*\"|'[^']*'|\([^)]*\)))?\s*\)"
)
_DEFINITION = re.compile(r"^\s{0,3}\[[^\]]+\]:\s*(?P<cible><[^>]+>|\S+)")
_SCHEME = re.compile(r"^[a-zA-Z][a-zA-Z0-9+.-]*:")
_PONCTUATION = re.compile(
    r"[\x00-\x1F!-,\.\/:-@\[-\^`\{-\xA9\xAB-\xB4\xB6-\xB9\xBB-\xBF"
    r"\xD7\xF7\u2000-\u206F\u2E00-\u2E7F]"
)
_LIEN_TITRE = re.compile(r"!?\[([^\]]*)\]\([^)]*\)")


@dataclass(frozen=True)
class Cassé:
    fichier: str
    ligne: int
    cible: str
    motif: str


def lignes_utiles(texte):
    """Lignes (numéro, contenu) hors blocs de code et commentaires HTML."""
    hors_code = []
    fence = None
    commentaire = False
    for numero, ligne in enumerate(texte.splitlines(), 1):
        if fence is not None:
            fermeture = re.match(r"^\s{0,3}" + re.escape(fence) + r"+\s*$", ligne)
            if fermeture:
                fence = None
            continue
        m = _FENCE.match(ligne)
        if m:
            fence = m.group(1)[0]
            continue
        if commentaire:
            fin = ligne.find("-->")
            if fin < 0:
                continue
            ligne = ligne[fin + 3:]
            commentaire = False
        while "<!--" in ligne:
            debut = ligne.find("<!--")
            fin = ligne.find("-->", debut + 4)
            if fin < 0:
                hors_code.append((numero, ligne[:debut]))
                commentaire = True
                break
            ligne = ligne[:debut] + ligne[fin + 3:]
        else:
            hors_code.append((numero, ligne))
    return hors_code


def cibles_ligne(ligne):
    """Cibles des liens en ligne et des définitions de référence d'une ligne."""
    propre = _CODE.sub("", ligne)
    propre = _COMMENTAIRE.sub("", propre)
    cibles = [m.group("cible") for m in _LIEN.finditer(propre)]
    definition = _DEFINITION.match(propre)
    if definition:
        cibles.append(definition.group("cible"))
    return cibles


def slug(titre):
    """Ancre GitHub d'un titre ATX : ponctuation retirée, espaces en tirets."""
    texte = _LIEN_TITRE.sub(r"\1", titre)
    texte = re.sub(r"<[^>]+>", "", texte)
    texte = _PONCTUATION.sub("", texte)
    return texte.strip().lower().replace(" ", "-")


def ancres(texte):
    """Liste des ancres de titres, avec le suffixe -1, -2… des doublons."""
    vus = {}
    resultat = []
    for _, ligne in lignes_utiles(texte):
        m = _TITRE.match(ligne)
        if not m or not m.group(1):
            continue
        titre = re.sub(r"\s+#+\s*$", "", m.group(1).strip())
        base = slug(titre)
        n = vus.get(base, 0)
        vus[base] = n + 1
        resultat.append(base if n == 0 else f"{base}-{n}")
    return resultat


def cible_relative(cible):
    """Faux si la cible est une adresse web ou un autre schéma : jamais testée."""
    return not (cible.startswith("//") or _SCHEME.match(cible))


def verifie(racine=RACINE):
    """Parcourt les .md et rend (nombre vérifié, liens cassés, adresses ignorées)."""
    fichiers = sorted(p for p in racine.rglob("*.md") if ".git" not in p.parts)
    cache_ancres = {}
    verifies = 0
    ignores = 0
    casses = []

    def charge_ancres(chemin):
        if chemin not in cache_ancres:
            cache_ancres[chemin] = set(ancres(chemin.read_text(encoding="utf-8")))
        return cache_ancres[chemin]

    for chemin in fichiers:
        relatif = chemin.relative_to(racine).as_posix()
        texte = chemin.read_text(encoding="utf-8")
        for numero, ligne in lignes_utiles(texte):
            for brut in cibles_ligne(ligne):
                cible = brut[1:-1] if brut.startswith("<") and brut.endswith(">") else brut
                if not cible_relative(cible):
                    ignores += 1
                    continue
                verifies += 1
                cible = unquote(cible)
                chemin_part, _, ancre = cible.partition("#")
                chemin_part = chemin_part.partition("?")[0]
                if not chemin_part:
                    cible_doc = chemin
                elif chemin_part.startswith("/"):
                    cible_doc = (racine / chemin_part.lstrip("/")).resolve()
                else:
                    cible_doc = (chemin.parent / chemin_part).resolve()
                if not cible_doc.exists():
                    casses.append(Cassé(relatif, numero, brut, "fichier absent"))
                    continue
                if ancre and cible_doc.is_file() and cible_doc.suffix.lower() == ".md":
                    if unquote(ancre) not in charge_ancres(cible_doc):
                        casses.append(Cassé(relatif, numero, brut, "ancre absente"))
    return verifies, casses, ignores


def main():
    verifies, casses, ignores = verifie()
    print(f"Liens relatifs vérifiés : {verifies}")
    print(f"Adresses web ignorées (non testées) : {ignores}")
    print(f"Liens cassés : {len(casses)}")
    if casses:
        print("| fichier | ligne | cible | motif |")
        print("|---|---:|---|---|")
        for c in casses:
            print(f"| {c.fichier} | {c.ligne} | `{c.cible}` | {c.motif} |")
    return 0


if __name__ == "__main__":
    sys.exit(main())
