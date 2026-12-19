#!/usr/bin/env python3
"""Corpus « texte dicté » synthétique de la mesure P2-768 (décision 192).

Familles de 120 cas, graine explicite (42 par défaut). Aucun audio : on simule
ce que ferait un transcripteur vocal à partir de texte inventé (voir
`agent/specs/P2-10.md` § 5 : la forme du texte, pas la qualité d'un
transcripteur). Les données sont fabriquées : noms de la liste du banc,
téléphones dans les plages réservées à la fiction par l'ARCEP, NIR à clé
calculée, adresses inventées, domaine `example.org`.

  noms_minuscules  noms mal orthographiés comme le ferait une transcription
                   (lettres perdues, accents perdus, sons réécrits), en
                   minuscules, sans ponctuation
  noms_capitale    les mêmes noms mal orthographiés, avec capitale initiale
  nir_dicte        NIR dicté en toutes lettres (chiffres, paires, groupes)
  telephone_dicte  téléphone dicté en toutes lettres (chiffres, paires,
                   « plus trente-trois »)
  dates_adresses   date de naissance (mois en lettres, année en toutes
                   lettres) et adresse (numéro et code postal en lettres)
  sans_ponctuation phrases avec nom, téléphone, e-mail, date, adresse et NIR
                   écrits en chiffres, mais sans ponctuation ni majuscule

  email_point_garde / email_point_ecrit / email_point_perdu   (P2-771)
                   e-mail dicté, trois façons plausibles de transcrire le
                   point : gardé (« nadia.benali@example.org »), écrit
                   « point » (« nadia point benali arobase example point
                   org »), perdu (« nadia benali@example org »). Ces trois
                   familles ne sont pas dans `mesure_dictee_p2768.sh`.

Chaque famille de noms a un **témoin** (`_temoin`) : les mêmes contextes avec le
nom bien orthographié, pour isoler l'effet de l'orthographe.

Les annotations suivent la transformation : le span d'une entité couvre
exactement les mots produits à partir de son texte d'origine.

Usage :
    python3 generate_corpus_dictee_p2768.py --seed 42 --out-dir transcrit
"""

import argparse
import json
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

from generate_corpus import NOMS, PRENOMS, make_nir  # noqa: E402
from generate_corpus_transcrit import (  # noqa: E402
    UNITES, groupe_en_lettres, mots, nombre)

N = 120  # cas par famille (fini quand : au moins 100)

AUTRES_NOMS = ["Bertrand", "Lambert", "Girard", "Faure", "Vasseur", "Perrot",
               "Chevalier", "Marchand", "Colin", "Gauthier", "Rousseau",
               "Beaumont", "Lemaire", "Dupuis", "Fournier", "Mercier",
               "Boucher", "Hamon", "Schneider", "Philippe", "Quentin",
               "Guichard", "Tournier", "Cheval"]
NOMS_BASE = NOMS + AUTRES_NOMS

MOIS = ["janvier", "février", "mars", "avril", "mai", "juin", "juillet",
        "août", "septembre", "octobre", "novembre", "décembre"]
VOIES = ["rue des lilas", "avenue de la gare", "impasse du moulin",
         "chemin des tilleuls", "place de la mairie", "rue victor hugo",
         "rue du stade", "avenue jean jaurès", "chemin du bois",
         "rue des écoles"]
COMMUNES = [("besançon", "25000"), ("vesoul", "70000"), ("belfort", "90000"),
            ("dole", "39100"), ("pontarlier", "25300"), ("morteau", "25500"),
            ("gray", "70100"), ("montbéliard", "25200")]
# Plages réservées à la fiction (ARCEP) : aucun numéro réel.
PREFIXES_TEL = ["0199 00", "0261 91", "0353 01", "0465 71", "0536 49",
                "0639 98", "0961 91"]

SANS_ACCENT = str.maketrans("àâäéèêëîïôöùûüç", "aaaeeeeiioouuuc")


def deforme(nom, rng):
    """Réécrit un nom comme une transcription phonétique pourrait le faire.
    Rend toujours une forme différente de `nom` en minuscules."""
    base = nom.lower()
    regles = [
        ("eau", "o"), ("ai", "e"), ("ph", "f"), ("ch", "sh"), ("qu", "k"),
        ("ou", "u"), ("gn", "ni"), ("y", "i"), ("ll", "l"), ("rr", "r"),
        ("tt", "t"), ("nn", "n"), ("ss", "s"), ("mm", "m"), ("in", "ain"),
        ("er", "é"), ("et", "é"),
    ]
    candidats = [(a, b) for a, b in regles if a in base]
    rng.shuffle(candidats)
    sortie = base
    for a, b in candidats[:rng.choice((1, 2))]:
        sortie = sortie.replace(a, b, 1)
    if rng.random() < 0.5:
        sortie = sortie.translate(SANS_ACCENT)
    if sortie == base:
        sortie = base[:-1] if len(base) > 4 else base + base[-1]
    return sortie


def assemble(segments):
    """segments : liste de (texte déjà en mots, type ou None). Rend
    (texte, entités) avec des offsets exacts."""
    parts, entites, pos = [], [], 0
    for texte, typ in segments:
        if not texte:
            continue
        if parts:
            parts.append(" ")
            pos += 1
        debut = pos
        parts.append(texte)
        pos += len(texte)
        if typ:
            entites.append({"type": typ, "start": debut, "end": pos})
    return "".join(parts), entites


def document(i, segments, **meta):
    texte, entites = assemble(segments)
    return {"id": i, "text": texte, "entities": entites, **meta}


# --- noms ------------------------------------------------------------------

CONTEXTES_NOM = [
    ("madame {} est venue pour la consultation", False),
    ("le docteur {} a vu le patient hier", False),
    ("dossier de {} à compléter avant lundi", False),
    ("bonjour je suis {} du service de soins", True),
    ("rendez-vous avec monsieur {} demain matin", False),
]


def famille_noms(rng, majuscule, temoin):
    docs = []
    for i in range(N):
        modele, avec_prenom = CONTEXTES_NOM[i % len(CONTEXTES_NOM)]
        nom = rng.choice(NOMS_BASE)
        graphie = nom.lower() if temoin else deforme(nom, rng)
        prenom = rng.choice(PRENOMS).lower()
        if majuscule:
            graphie = graphie.capitalize()
            prenom = prenom.capitalize()
        cible = f"{prenom} {graphie}" if avec_prenom else graphie
        avant, apres = modele.split("{}")
        docs.append(document(i, [(avant.strip(), None), (cible, "nom"),
                                 (apres.strip(), None)]))
    return docs


# --- NIR -------------------------------------------------------------------

def dicte(chiffres, mode):
    """Chiffres → mots, comme `generate_corpus_transcrit` (variante de base).
    La lettre d'un NIR corse (2A, 2B) se dit « a » ou « b »."""
    if any(c.isalpha() for c in chiffres):
        return " ".join(UNITES[int(c)] if c.isdigit() else c.lower()
                        for c in chiffres)
    return " ".join(groupe_en_lettres(chiffres, mode))


def par_paires(chiffres):
    return " ".join(dicte(chiffres[j:j + 2], "groupes")
                    for j in range(0, len(chiffres), 2))


def famille_nir(rng):
    docs = []
    contextes = ["numéro de sécurité sociale {} merci",
                 "son numéro insee est {} à vérifier", "nir {}"]
    for i in range(N):
        nir = make_nir(rng)
        mode = ("chiffres", "paires", "groupes")[i % 3]
        if mode == "paires":
            mots_nir = par_paires(nir)
        elif mode == "groupes":
            # 1 85 05 78 006 084 36 : chaque groupe se dit comme un nombre
            decoupe = [nir[0], nir[1:3], nir[3:5], nir[5:7], nir[7:10],
                       nir[10:13], nir[13:15]]
            mots_nir = " ".join(dicte(g, "groupes") for g in decoupe)
        else:
            mots_nir = dicte(nir, "chiffres")
        # le contexte tourne indépendamment du mode (i % 3), sinon chaque mode
        # n'aurait qu'un seul contexte et les deux effets seraient confondus
        avant, apres = contextes[(i // 3) % 3].split("{}")
        docs.append(document(i, [(avant.strip(), None), (mots_nir, "nir"),
                                 (apres.strip(), None)], mode=mode))
    return docs


# --- téléphone -------------------------------------------------------------

def famille_telephone(rng):
    docs = []
    contextes = ["appelez le {} avant midi", "numéro de téléphone {}",
                 "joignable au {} en semaine"]
    for i in range(N):
        pre = rng.choice(PREFIXES_TEL).replace(" ", "")
        tel = pre + f"{rng.randrange(10000):04d}"
        mode = ("chiffres", "paires", "plus_trente_trois")[i % 3]
        if mode == "chiffres":
            mots_tel = dicte(tel, "chiffres")
        elif mode == "paires":
            mots_tel = par_paires(tel)
        else:
            # +33 1 99 00 xx xx : le zéro de tête tombe
            mots_tel = ("plus trente-trois " + dicte(tel[1], "chiffres") + " "
                        + par_paires(tel[2:]))
        # le contexte tourne indépendamment du mode (i % 3), sinon chaque mode
        # n'aurait qu'un seul contexte et les deux effets seraient confondus
        avant, apres = contextes[(i // 3) % 3].split("{}")
        docs.append(document(i, [(avant.strip(), None),
                                 (mots_tel, "telephone"),
                                 (apres.strip(), None)], mode=mode))
    return docs


# --- dates et adresses en toutes lettres -----------------------------------

def annee_en_lettres(annee, style):
    """« mille neuf cent trente » ou « dix-neuf cent trente » (1930-1999) ;
    « deux mille dix » (2000-2010)."""
    reste = annee % 100
    if annee >= 2000:
        tete = "deux mille"
    elif style == "mille":
        tete = "mille neuf cent"
    else:
        tete = "dix-neuf cent"
    return tete + (" " + nombre(reste) if reste else "")


def milliers_en_lettres(n):
    m, r = divmod(n, 1000)
    tete = "mille" if m == 1 else nombre(m) + " mille"
    return tete + (" " + nombre(r) if r else "")


def famille_dates_adresses(rng):
    docs = []
    for i in range(N):
        if i % 2 == 0:
            jour = rng.randrange(1, 29)
            mois = rng.choice(MOIS)
            annee = rng.randrange(1930, 2011)
            style = rng.choice(("mille", "dix_neuf_cent"))
            jour_mots = "premier" if jour == 1 else nombre(jour)
            date = f"{jour_mots} {mois} {annee_en_lettres(annee, style)}"
            avant = rng.choice(["patiente née le", "patient né le",
                                "date de naissance"])
            docs.append(document(i, [(avant, None), (date, "date_naissance"),
                                     ("admission ce matin", None)],
                                 famille="date"))
        else:
            numero = nombre(rng.randrange(1, 120))
            voie = rng.choice(VOIES)
            commune, cp = rng.choice(COMMUNES)
            if rng.random() < 0.5:
                cp_mots, forme = milliers_en_lettres(int(cp)), "cp_nombre"
            else:
                cp_mots = " ".join(UNITES[int(c)] for c in cp)
                forme = "cp_chiffres"
            adresse = f"{numero} {voie} {cp_mots} {commune}"
            avant = rng.choice(["elle habite au", "adresse du patient",
                                "courrier à envoyer au"])
            docs.append(document(i, [(avant, None), (adresse, "adresse"),
                                     ("merci", None)],
                                 famille="adresse", forme=forme))
    return docs


# --- texte sans ponctuation (chiffres conservés) ----------------------------

def famille_sans_ponctuation(rng):
    """Phrases normales, puis casse et ponctuation retirées comme le fait
    `generate_corpus_transcrit` (variante `sans_ponctuation`)."""
    docs = []
    for i in range(N):
        prenom, nom = rng.choice(PRENOMS), rng.choice(NOMS_BASE)
        tel = rng.choice(PREFIXES_TEL).replace(" ", "") \
            + f"{rng.randrange(10000):04d}"
        tel_fmt = " ".join(tel[j:j + 2] for j in range(0, 10, 2))
        mel = f"{prenom.lower()}.{nom.lower()}@example.org"
        jour, mois, annee = (rng.randrange(1, 29), rng.randrange(1, 13),
                             rng.randrange(1930, 2011))
        date = f"{jour:02d}/{mois:02d}/{annee}"
        commune, cp = rng.choice(COMMUNES)
        adresse = f"{rng.randrange(1, 120)} {rng.choice(VOIES)}, {cp} {commune}"
        nir = make_nir(rng)
        nir_fmt = (f"{nir[0]} {nir[1:3]} {nir[3:5]} {nir[5:7]} {nir[7:10]} "
                   f"{nir[10:13]} {nir[13:15]}")
        forme = i % 3
        if forme == 0:
            segs = [("Mme", None), (f"{prenom} {nom},", "nom"),
                    ("née le", None), (f"{date},", "date_naissance"),
                    ("habite", None), (f"{adresse}.", "adresse"),
                    ("Tél :", None), (f"{tel_fmt}.", "telephone")]
        elif forme == 1:
            segs = [("Dossier de", None), (f"{prenom} {nom} ;", "nom"),
                    ("contact :", None), (f"{mel},", "email"),
                    ("téléphone", None), (f"{tel_fmt}.", "telephone"),
                    ("Sécu :", None), (f"{nir_fmt}.", "nir")]
        else:
            segs = [("Le Dr", None), (f"{nom} ({prenom})", "nom"),
                    ("reçoit au", None), (f"{adresse}.", "adresse"),
                    ("Joindre le", None), (tel_fmt, "telephone"),
                    ("ou", None), (f"{mel}.", "email")]
        parts = []
        for texte, typ in segs:
            m = mots(texte, "sans_ponctuation", None)
            if typ and not m:
                raise ValueError(f"entité vide après transformation, doc {i}")
            if m:
                parts.append((" ".join(m), typ))
        docs.append(document(i, parts, forme=forme))
    return docs


# --- e-mail dicté : trois façons de transcrire le point (P2-771) -----------

CONTEXTES_EMAIL = [
    "contact {}", "écrivez à {}", "son adresse mail est {}",
    "envoyez le compte rendu à {}",
]


def famille_email(variante):
    """Un e-mail inventé par cas, écrit selon `variante` :
    garde  (« prenom.nom@example.org »), ecrit (« prenom point nom arobase
    example point org »), perdu (« prenom nom@example org »)."""
    def fabrique(rng):
        docs = []
        for i in range(N):
            prenom = rng.choice(PRENOMS).lower().translate(SANS_ACCENT)
            nom = rng.choice(NOMS_BASE).lower().translate(SANS_ACCENT)
            if variante == "garde":
                mel = f"{prenom}.{nom}@example.org"
            elif variante == "ecrit":
                mel = f"{prenom} point {nom} arobase example point org"
            else:
                mel = f"{prenom} {nom}@example org"
            contexte = CONTEXTES_EMAIL[i % len(CONTEXTES_EMAIL)]
            avant, apres = contexte.split("{}")
            docs.append(document(i, [(avant.strip(), None), (mel, "email")],
                                 variante=variante, contexte=i % len(CONTEXTES_EMAIL)))
        return docs
    return fabrique

FAMILLES = {
    "noms_minuscules": lambda r: famille_noms(r, False, False),
    "noms_minuscules_temoin": lambda r: famille_noms(r, False, True),
    "noms_capitale": lambda r: famille_noms(r, True, False),
    "noms_capitale_temoin": lambda r: famille_noms(r, True, True),
    "nir_dicte": famille_nir,
    "telephone_dicte": famille_telephone,
    "dates_adresses": famille_dates_adresses,
    "sans_ponctuation": famille_sans_ponctuation,
    "email_point_garde": famille_email("garde"),
    "email_point_ecrit": famille_email("ecrit"),
    "email_point_perdu": famille_email("perdu"),
}


def main():
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("--seed", type=int, default=42)
    p.add_argument("--out-dir", default=".")
    a = p.parse_args()
    os.makedirs(a.out_dir, exist_ok=True)
    for nom, fabrique in FAMILLES.items():
        rng = random.Random(f"{a.seed}-{nom}")
        docs = fabrique(rng)
        chemin = os.path.join(a.out_dir, f"corpus_dictee_{nom}.jsonl")
        with open(chemin, "w", encoding="utf-8") as f:
            for d in docs:
                f.write(json.dumps(d, ensure_ascii=False) + "\n")
        nb = sum(len(d["entities"]) for d in docs)
        print(f"{chemin} : {len(docs)} documents, {nb} entités")


if __name__ == "__main__":
    main()
