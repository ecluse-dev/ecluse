#!/usr/bin/env python3
"""Corpus « patronyme répété » (P2-394, mesure ; rien n'est corrigé).

Défaut visé (décision 56, relevé par la sonde sur `main`) : quand un même
patronyme revient sous deux formes dans un texte, `Ecluse.restore(r.maskedText,
r.mapping)` ne rend pas le texte d'origine. Exemples : « VERDIER, Sophie est
suivie. Mme VERDIER sortira. » (la civilité disparaît) et « Fille : Claire MAS,
06 12 34 56 78.⏎MAS, Pierre est suivi. » (deux personnes distinctes de même
patronyme reçoivent le même jeton, « Claire » est répété).

Ce corpus ne dépend d'aucun moteur : il porte le texte d'origine, les
mentions (forme, personne, positions exactes) et les patronymes. 
`score_patronyme_repete.py` en tire les taux ; `mesure_patronyme_repete.dart`
fait passer le texte par `Ecluse.redact` puis `Ecluse.restore` (chemin du
produit).

Groupes :
- `meme_personne` : une personne, deux mentions, toutes les paires ordonnées de
  formes (`famille` vaut `meme_ecriture`, témoin, quand les deux formes sont
  identiques, `ecritures_differentes` sinon) ;
- `homonymes` : deux personnes différentes de même patronyme et de prénoms
  différents (la civilité, quand il y en a une, est de sexe opposé : un
  couple) ;
- `deux_noms` (témoin) : deux personnes de patronymes différents.

Formes : `virgule` (« NOM, Prénom »), `civ_nom` (« Mme NOM »), `civ_prenom_nom`,
`prenom_nom` (« Prénom NOM »), `nom` (« NOM » seul), `liste` (« Prénom NOM »
dans une énumération « A, B et C », avec deux autres personnes de noms
différents).

Axes : `casse` (`capitales` : NOM en capitales ; `mixte` : « Nom »), `suite`
(ce qui suit chaque mention : `verbe` « arrive demain », `point` « . »,
`tel` « , 06 12 34 56 78. »). Le téléphone est le faux numéro classique.

Prénoms et noms fabriqués : aucune donnée personnelle. Graine fixe.

CORPUS ÉTENDU (P2-426, `--etendu`). Le corpus ci-dessus (648 documents) ne
couvre que deux mentions, une forme à la fois ; il n'a pas vu les régressions
de #758 (P2-416) relevées par la sonde le 6 décembre. `--etendu` écrit un
autre fichier, qui ne remplace pas le premier : chaque document y a autant de
mentions que la phrase en demande, chaque mention porte la personne qu'elle
désigne (`personne`), son rôle (`patronyme`, `prenom` ou `complet`) et ce qui
doit être masqué (`nom`, `prenom`). `score_patronyme_repete.py` en tire, par
famille : liaisons à tort (deux personnes, même base de jeton), séparations à
tort (même personne, bases différentes), restauration fausse, patronyme ou
prénom en clair. Les paires dont la vérité n'est pas tranchable (« MAS » d'une
énumération face à « Claire MAS », par exemple) sont déclarées dans `indet` et
ne sont pas notées ; elles restent visibles dans la comparaison de deux
révisions, qui compte les liaisons modifiées sans juger.

Familles (`famille` / `variante`), avec les cas de la sonde qu'elles
reproduisent (champ `sonde`, numéros du 2e rapport de la sonde sur #758 ;
D01 à D04, B04 et B05 sont les six « liaisons dégradées » du 1er rapport) :
- `enum_patronymes` : énumération de patronymes après un patronyme établi ;
- `enum_mixte` : « NOM, Prénom, NOM, Prénom » ;
- `civ_nom_apres_virgule` : « Mme NOM » face à « NOM, Prénom » d'une autre
  personne ;
- `mention_coupee` : première mention coupée par la détection (patronyme-
  sigle, particule en capitales) ;
- `prenom_sans_accent`, `prenom_compose`, `prenom_capitales` ;
- `prenom_homonyme_patronyme` : prénom qui est aussi un patronyme ;
- `base_virgule` : le cas de base de #758 et les écritures de la virgule que la
  règle ne reconnaît pas (saut de ligne, espace fine, minuscules, initiale) ;
- `temoin_sans_personne` : textes sans personne (« la MAS, Pierre angulaire »).
Le sigle « MAS » et les noms « Fabre », « Duprat »… sont inventés ; les
prénoms qui sont aussi des patronymes (Martin, Lucas…) sont des mots du
lexique, sans personne derrière.

Usage :
    python3 bench/generate_corpus_patronyme_repete.py --seed 42 \\
        --out bench/patronyme_repete/corpus.jsonl [--repetitions 2]
    python3 bench/generate_corpus_patronyme_repete.py --seed 42 --etendu \\
        --out bench/patronyme_repete/corpus_etendu.jsonl [--repetitions 3]
"""

import argparse
import json
import os
import random
from types import SimpleNamespace

PRENOMS_F = ["Sophie", "Camille", "Hélène", "Nadia", "Élodie", "Claire",
             "Juliette", "Mathilde"]
PRENOMS_H = ["Julien", "Marc", "Thomas", "Hugo", "Antoine", "Nicolas",
             "Bastien", "Étienne", "Jean", "Pierre"]
NOMS = ["Duprat", "Verdier", "Marchand", "Delorme", "Garnier", "Lefèvre",
        "Aubry", "Chauvet", "Brunet", "Reynaud", "Fabre", "Costa", "Mas"]

FORMES = ["virgule", "civ_nom", "civ_prenom_nom", "prenom_nom", "nom", "liste"]
FORMES_HOMONYMES = ["virgule", "prenom_nom", "civ_nom"]
CASSES = ["capitales", "mixte"]
SUITES = ["verbe", "point", "tel"]

SUFFIXES = {
    "verbe": (" arrive demain.", " sortira lundi."),
    "point": (".", "."),
    "tel": (", 06 12 34 56 78.", "."),
}
ENUMERATION = {  # deux figurants de noms différents, jamais le patronyme
    "avant": ("Léa Moreau", "Paul Giraud"),
}


def nom_ecrit(nom, casse):
    return nom.upper() if casse == "capitales" else nom


def ecrire(forme, prenom, nom, sexe, civ, casse):
    n = nom_ecrit(nom, casse)
    c = civ if sexe == "f" else "M."
    if forme == "virgule":
        return f"{n}, {prenom}"
    if forme == "civ_nom":
        return f"{c} {n}"
    if forme == "civ_prenom_nom":
        return f"{c} {prenom} {n}"
    if forme in ("prenom_nom", "liste"):
        return f"{prenom} {n}"
    if forme == "nom":
        return n
    raise ValueError(forme)


def assemble(mentions, suite):
    """Texte à deux mentions et leurs positions.

    `mentions` : liste de (forme, texte). La forme `liste` est placée dans une
    énumération « Présents : X, Y et Z » (la mention en est le premier ou le
    dernier terme) ; les autres formes ouvrent une phrase suivie du suffixe.
    """
    s1, s2 = SUFFIXES[suite]
    morceaux = []
    pos = []
    texte = ""
    for i, (forme, t) in enumerate(mentions):
        if i == 1:
            texte += " " if morceaux else ""
            texte += "Puis " if forme != "liste" else "Ensuite : "
        elif forme == "liste":
            texte += "Présents : "
        if forme == "liste":
            fig = ENUMERATION["avant"]
            texte += f"{fig[0]}, "
            d = len(texte)
            texte += t
            pos.append((d, d + len(t)))
            texte += f" et {fig[1]}."
        else:
            d = len(texte)
            texte += t
            pos.append((d, d + len(t)))
            texte += (s1, s2)[i]
        morceaux.append(t)
    return texte, pos


def une_personne(rng, interdits=()):
    sexe = rng.choice("fh")
    prenom = rng.choice(PRENOMS_F if sexe == "f" else PRENOMS_H)
    nom = rng.choice([n for n in NOMS if n not in interdits])
    return sexe, prenom, nom


def construit(seed, repetitions=2):
    rng = random.Random(f"{seed}:patronyme_repete")
    docs = []

    def ajoute(groupe, famille, casse, suite, mentions, noms):
        texte, pos = assemble([(m["forme"], m["texte"]) for m in mentions],
                              suite)
        docs.append({
            "id": f"pr-{len(docs) + 1:04d}", "text": texte, "groupe": groupe,
            "famille": famille, "casse": casse, "suite": suite, "noms": noms,
            "mentions": [{"forme": m["forme"], "personne": m["personne"],
                          "start": a, "end": b}
                         for m, (a, b) in zip(mentions, pos)],
        })

    for f1 in FORMES:
        for f2 in FORMES:
            for casse in CASSES:
                for suite in SUITES:
                    for _ in range(repetitions):
                        sexe, prenom, nom = une_personne(rng)
                        civ = rng.choice(["Madame", "Mme"])
                        ms = [{"forme": f, "personne": 0,
                               "texte": ecrire(f, prenom, nom, sexe, civ, casse)}
                              for f in (f1, f2)]
                        fam = "meme_ecriture" if f1 == f2 else "ecritures_differentes"
                        ajoute("meme_personne", fam, casse, suite, ms, [nom])
    for f1 in FORMES_HOMONYMES:
        for f2 in FORMES_HOMONYMES:
            for casse in CASSES:
                for suite in SUITES:
                    for _ in range(repetitions):
                        sexe1, prenom1, nom = une_personne(rng)
                        sexe2 = "h" if sexe1 == "f" else "f"
                        prenom2 = rng.choice(
                            PRENOMS_F if sexe2 == "f" else PRENOMS_H)
                        while prenom2 == prenom1:
                            prenom2 = rng.choice(
                                PRENOMS_F if sexe2 == "f" else PRENOMS_H)
                        ms = [
                            {"forme": f1, "personne": 0, "texte": ecrire(
                                f1, prenom1, nom, sexe1, "Mme", casse)},
                            {"forme": f2, "personne": 1, "texte": ecrire(
                                f2, prenom2, nom, sexe2, "Mme", casse)},
                        ]
                        ajoute("homonymes", "deux_personnes_meme_nom", casse,
                               suite, ms, [nom])
    for f1 in FORMES_HOMONYMES:
        for f2 in FORMES_HOMONYMES:
            for casse in CASSES:
                for suite in SUITES:
                    for _ in range(repetitions):
                        sexe1, prenom1, nom1 = une_personne(rng)
                        sexe2, prenom2, nom2 = une_personne(rng, (nom1,))
                        ms = [
                            {"forme": f1, "personne": 0, "texte": ecrire(
                                f1, prenom1, nom1, sexe1, "Mme", casse)},
                            {"forme": f2, "personne": 1, "texte": ecrire(
                                f2, prenom2, nom2, sexe2, "Mme", casse)},
                        ]
                        ajoute("deux_noms", "deux_noms_differents", casse,
                               suite, ms, [nom1, nom2])
    return docs


# --------------------------------------------------------------------------
# Corpus étendu (P2-426)
# --------------------------------------------------------------------------

NOMS1 = ["Mas", "Fabre", "Garnier", "Delorme", "Aubry"]   # « Mas » : sigle
NOMS_AUTRES = ["Duprat", "Leroux", "Brunet", "Costa", "Reynaud", "Chauvet",
               "Verdier", "Marchand", "Lefèvre"]
PRENOMS_PATRONYMES = ["Martin", "Lucas", "Thomas", "Bernard", "Laurent", "Rose"]
PRENOMS_ACCENT = [("Élodie", "Elodie"), ("Hélène", "Helene"),
                  ("Étienne", "Etienne"), ("Mélanie", "Melanie"),
                  ("Cécile", "Cecile")]
PRENOMS_COMPOSES = ["Pierre-Yves", "Jean-Pierre", "Anne-Marie", "Marie-Laure",
                    "Claire-Lise"]
CASSES_ETENDUES = ("capitales", "mixte")


def nom_ecrit_e(nom, casse):
    if casse == "capitales":
        return nom.upper()
    if casse == "minuscules":
        return nom.lower()
    return nom


def M(texte, personne, role, nom=None, prenom=None):
    """Une mention : `role` vaut `patronyme`, `prenom` ou `complet` ; `nom` et
    `prenom` sont les mots qui doivent être masqués dans `texte`."""
    return {"texte": texte, "personne": personne, "role": role, "nom": nom,
            "prenom": prenom}


def compose(items):
    """Texte, mentions (avec positions) à partir d'une liste de chaînes et de
    mentions."""
    texte = ""
    mentions = []
    for it in items:
        if isinstance(it, str):
            texte += it
            continue
        d = len(texte)
        texte += it["texte"]
        m = dict(it)
        m["start"], m["end"] = d, len(texte)
        del m["texte"]
        mentions.append(m)
    return texte, mentions


TEMPLATES = []


def tpl(famille, variante, sonde=(), casses=CASSES_ETENDUES, pool=NOMS1):
    def deco(fn):
        TEMPLATES.append({"famille": famille, "variante": variante,
                          "sonde": list(sonde), "casses": casses,
                          "pool": pool, "build": fn})
        return fn
    return deco


def _virgule(c, s1, prenom, personne, sep=", "):
    """« NOM, Prénom » : deux mentions de la même personne."""
    return [M(s1, personne, "patronyme", nom=c.S1), sep,
            M(prenom, personne, "prenom", prenom=prenom)]


# -- énumération de patronymes après un patronyme établi --------------------

@tpl("enum_patronymes", "apres_prenom_nom_puis_mme", ["D01"])
def _(c):
    return ([M(f"{c.Q} {c.S1}", 0, "complet", nom=c.S1, prenom=c.Q),
             " est venue. ", M(c.S1, 1, "patronyme", nom=c.S1), ", ",
             M(c.S2, 2, "patronyme", nom=c.S2), " sont venus. ",
             M(f"Mme {c.S2}", 3, "patronyme", nom=c.S2), " revient."],
            [[0, 1], [2, 3]])


@tpl("enum_patronymes", "mme_avant_et_troisieme_nom", ["D02"])
def _(c):
    return ([M(f"Mme {c.S2}", 1, "patronyme", nom=c.S2), " et ",
             M(f"{c.Q} {c.S1}", 0, "complet", nom=c.S1, prenom=c.Q),
             " sont venues. ", M(c.S1, 2, "patronyme", nom=c.S1), ", ",
             M(c.S2, 3, "patronyme", nom=c.S2), " et ",
             M(c.S3, 4, "patronyme", nom=c.S3), " sont cités."],
            [[0, 2], [1, 3]])


@tpl("enum_patronymes", "prenom_nom_puis_nom_seul", ["D03"])
def _(c):
    return ([M(f"{c.Q} {c.S1}", 0, "complet", nom=c.S1, prenom=c.Q),
             " est venue. ", M(c.S1, 1, "patronyme", nom=c.S1), ", ",
             M(c.S2, 2, "patronyme", nom=c.S2), " et ",
             M(c.S3, 3, "patronyme", nom=c.S3), " sont venus. ",
             M(f"{c.P} {c.S2}", 4, "complet", nom=c.S2, prenom=c.P),
             " revient. ", M(c.S2, 4, "patronyme", nom=c.S2), " part."],
            [[0, 1], [2, 4]])


@tpl("enum_patronymes", "temoin_sans_nom_voisin", [])
def _(c):
    return ([M(f"{c.Q} {c.S1}", 0, "complet", nom=c.S1, prenom=c.Q),
             " est venue. ", M(c.S1, 1, "patronyme", nom=c.S1), ", ",
             M(c.S2, 2, "patronyme", nom=c.S2), " sont venus."],
            [[0, 1]])


# -- énumération mixte « NOM, Prénom, NOM, Prénom » -------------------------

@tpl("enum_mixte", "mme_nom_avant", ["N20", "X06"])
def _(c):
    return ([M(f"{c.Q} {c.S1}", 0, "complet", nom=c.S1, prenom=c.Q),
             " et ", M(f"Mme {c.S2}", 1, "patronyme", nom=c.S2), ". "]
            + _virgule(c, c.S1, c.P, 2) + [", "]
            + [M(c.S2, 3, "patronyme", nom=c.S2), ", ",
               M(c.P2, 3, "prenom", prenom=c.P2), " sont suivis."], [])


@tpl("enum_mixte", "mme_nom_apres", ["N46"])
def _(c):
    return ([M(f"{c.Q} {c.S1}", 0, "complet", nom=c.S1, prenom=c.Q),
             " est venue. "] + _virgule(c, c.S1, c.P, 1) + [", "]
            + [M(c.S2, 2, "patronyme", nom=c.S2), ", ",
               M(c.P2, 2, "prenom", prenom=c.P2), " sont suivis. ",
               M(f"Mme {c.S2}", 3, "patronyme", nom=c.S2), " revient."], [])


@tpl("enum_mixte", "autre_prenom_nom_avant", ["N21"])
def _(c):
    return ([M(f"{c.P3} {c.S2}", 0, "complet", nom=c.S2, prenom=c.P3),
             " est là. "] + _virgule(c, c.S1, c.P, 1) + [", "]
            + [M(c.S2, 2, "patronyme", nom=c.S2), ", ",
               M(c.P2, 2, "prenom", prenom=c.P2), " sont suivis."], [])


@tpl("enum_mixte", "meme_prenom_nom_avant", ["N22"])
def _(c):
    return ([M(f"{c.P2} {c.S2}", 0, "complet", nom=c.S2, prenom=c.P2),
             " est là. "] + _virgule(c, c.S1, c.P, 1) + [", "]
            + [M(c.S2, 0, "patronyme", nom=c.S2), ", ",
               M(c.P2, 0, "prenom", prenom=c.P2), " sont suivis."], [])


@tpl("enum_mixte", "sans_voisin", ["N19"])
def _(c):
    return ([M(f"{c.Q} {c.S1}", 0, "complet", nom=c.S1, prenom=c.Q),
             " est venue. "] + _virgule(c, c.S1, c.P, 1) + [", "]
            + [M(c.S2, 2, "patronyme", nom=c.S2), ", ",
               M(c.P2, 2, "prenom", prenom=c.P2), " sont suivis."], [])


# -- « Mme NOM » face à « NOM, Prénom » d'une autre personne ----------------

@tpl("civ_nom_apres_virgule", "mme_nom_apres", ["A30", "X03"])
def _(c):
    return ([M(f"{c.Q} {c.S1}", 0, "complet", nom=c.S1, prenom=c.Q),
             " est venue. "] + _virgule(c, c.S1, c.P, 1)
            + [" est suivi. ", M(f"Mme {c.S1}", 0, "patronyme", nom=c.S1),
               " revient."], [])


@tpl("civ_nom_apres_virgule", "mme_nom_apres_prenom_patronyme", ["N04"])
def _(c):
    return ([M(f"{c.Q} {c.S1}", 0, "complet", nom=c.S1, prenom=c.Q),
             " est venue. "] + _virgule(c, c.S1, c.Pn, 1)
            + [" est suivi. ", M(f"Mme {c.S1}", 0, "patronyme", nom=c.S1),
               " revient."], [])


@tpl("civ_nom_apres_virgule", "mme_nom_avant", ["A05", "X07"])
def _(c):
    return ([M(f"Mme {c.S1}", 0, "patronyme", nom=c.S1), " est venue. "]
            + _virgule(c, c.S1, c.P, 1) + [" est suivi."], [])


@tpl("civ_nom_apres_virgule", "virgule_puis_mme_nom", ["A31"])
def _(c):
    return (_virgule(c, c.S1, c.P, 1)
            + [" est suivi. ", M(f"Mme {c.S1}", 0, "patronyme", nom=c.S1),
               " est venue."], [])


# -- première mention coupée par la détection -------------------------------

def _meme_personne_virgule(c, entete, civ_apres):
    pren = c.PRE
    items = [M(entete, 0, "complet", nom=c.S1, prenom=pren), " est venu. "]
    items += _virgule(c, c.S1, pren, 0) + [" est suivi."]
    if civ_apres:
        items += [" ", M(f"{civ_apres} {c.S1}", 0, "patronyme", nom=c.S1),
                  " revient."]
    return items, []


@tpl("mention_coupee", "m_prenom_nom_puis_m_nom", ["B04"], pool=["Mas", "Fabre"])
def _(c):
    c.PRE = c.P
    return _meme_personne_virgule(c, f"M. {c.P} {c.S1}", "M.")


@tpl("mention_coupee", "mme_prenom_nom_puis_mme_nom", ["B05"],
     pool=["Mas", "Fabre"])
def _(c):
    c.PRE = c.Q
    return _meme_personne_virgule(c, f"Mme {c.Q} {c.S1}", "Mme")


@tpl("mention_coupee", "mme_prenom_nom_sans_relance", [], pool=["Mas", "Fabre"])
def _(c):
    c.PRE = c.Q
    return _meme_personne_virgule(c, f"Mme {c.Q} {c.S1}", None)


@tpl("mention_coupee", "dr_prenom_nom", [], pool=["Mas", "Fabre"])
def _(c):
    c.PRE = c.P
    return _meme_personne_virgule(c, f"Dr {c.P} {c.S1}", None)


def _particule(c, meme):
    pre = c.Q if meme else c.P
    return ([M(f"{c.Q} {c.PART} {c.S1}", 0, "complet", nom=c.S1, prenom=c.Q),
             " est venue. ",
             M(f"{c.PART} {c.S1}", 0 if meme else 1, "patronyme", nom=c.S1),
             ", ", M(pre, 0 if meme else 1, "prenom", prenom=pre),
             " est suivie."], [])


@tpl("mention_coupee", "particule_deux_personnes", [], pool=["Mas", "Fabre"])
def _(c):
    return _particule(c, False)


@tpl("mention_coupee", "particule_meme_personne", [], pool=["Mas", "Fabre"])
def _(c):
    return _particule(c, True)


# -- prénom écrit sans accent ------------------------------------------------

def _accent(c, a, b):
    return ([M(f"{a} {c.S1}", 0, "complet", nom=c.S1, prenom=a),
             " est venue. ", M(c.S1, 0, "patronyme", nom=c.S1), ", ",
             M(b, 0, "prenom", prenom=b), " est suivie."], [])


@tpl("prenom_sans_accent", "accent_puis_sans", ["B15", "X08"])
def _(c):
    return _accent(c, c.ACC[0], c.ACC[1])


@tpl("prenom_sans_accent", "sans_puis_accent", [])
def _(c):
    return _accent(c, c.ACC[1], c.ACC[0])


@tpl("prenom_sans_accent", "temoin_meme_ecriture", [])
def _(c):
    return _accent(c, c.ACC[0], c.ACC[0])


# -- prénom composé ----------------------------------------------------------

@tpl("prenom_compose", "trait_deux_personnes", ["A15", "A16", "N11", "X01", "X09"])
def _(c):
    return ([M(f"{c.Q} {c.S1}", 0, "complet", nom=c.S1, prenom=c.Q),
             " est venue. "] + _virgule(c, c.S1, c.PC, 1) + [" est suivi."], [])


@tpl("prenom_compose", "trait_deux_personnes_puis_mme", ["N14"])
def _(c):
    return ([M(f"{c.Q} {c.S1}", 0, "complet", nom=c.S1, prenom=c.Q),
             " est venue. "] + _virgule(c, c.S1, c.PC, 1)
            + [" est suivie. ", M(f"Mme {c.S1}", 0, "patronyme", nom=c.S1),
               " revient."], [])


@tpl("prenom_compose", "trait_meme_personne", ["N12"])
def _(c):
    return ([M(f"{c.PC} {c.S1}", 0, "complet", nom=c.S1, prenom=c.PC),
             " est venue. "] + _virgule(c, c.S1, c.PC, 0) + [" est suivie."], [])


@tpl("prenom_compose", "espace_deux_personnes", ["A17", "N13"])
def _(c):
    pe = c.PC.replace("-", " ")
    return ([M(f"{c.Q} {c.S1}", 0, "complet", nom=c.S1, prenom=c.Q),
             " est venue. "] + _virgule(c, c.S1, pe, 1) + [" est suivie."], [])


@tpl("prenom_compose", "espace_meme_personne", ["B09"])
def _(c):
    pe = c.PC.replace("-", " ")
    return ([M(f"{pe} {c.S1}", 0, "complet", nom=c.S1, prenom=pe),
             " est venue. "] + _virgule(c, c.S1, pe, 0) + [" est suivie."], [])


# -- prénom en capitales -----------------------------------------------------

@tpl("prenom_capitales", "deux_personnes", ["A18"])
def _(c):
    return ([M(f"{c.Q} {c.S1}", 0, "complet", nom=c.S1, prenom=c.Q),
             " est venue. "] + _virgule(c, c.S1, c.P.upper(), 1)
            + [" est suivi."], [])


@tpl("prenom_capitales", "deux_personnes_puis_prenom_nom", ["N45", "X10"])
def _(c):
    return ([M(f"{c.Q} {c.S1}", 0, "complet", nom=c.S1, prenom=c.Q),
             " est venue. "] + _virgule(c, c.S1, c.P.upper(), 1)
            + [" est suivi. ", M(f"{c.P} {c.S1}", 1, "complet", nom=c.S1,
                                prenom=c.P), " revient."], [])


@tpl("prenom_capitales", "meme_personne", ["N15", "N16"])
def _(c):
    return ([M(f"{c.Q} {c.S1}", 0, "complet", nom=c.S1, prenom=c.Q),
             " est venue. "] + _virgule(c, c.S1, c.Q.upper(), 0)
            + [" est suivie."], [])


# -- prénom qui est aussi un patronyme --------------------------------------

@tpl("prenom_homonyme_patronyme", "autre_prenom_nom_avant", ["N10", "N28", "X05"])
def _(c):
    sn = nom_ecrit_e(c.Pn, c.casse)
    return ([M(f"{c.Q} {c.S1}", 0, "complet", nom=c.S1, prenom=c.Q), " et ",
             M(f"{c.P} {sn}", 1, "complet", nom=sn, prenom=c.P), ". "]
            + _virgule(c, c.S1, c.Pn, 2) + [" est suivi."], [[1, 2]])


@tpl("prenom_homonyme_patronyme", "sans_autre_mention", ["N01", "N02", "N03"])
def _(c):
    return ([M(f"{c.Q} {c.S1}", 0, "complet", nom=c.S1, prenom=c.Q),
             " est venue. "] + _virgule(c, c.S1, c.Pn, 1) + [" est suivi."], [])


@tpl("prenom_homonyme_patronyme", "meme_personne", ["N06", "N07", "N08"])
def _(c):
    return ([M(f"{c.Pn} {c.S1}", 0, "complet", nom=c.S1, prenom=c.Pn),
             " est venu. "] + _virgule(c, c.S1, c.Pn, 0) + [" est suivi."], [])


@tpl("prenom_homonyme_patronyme", "puis_mme_nom_du_prenom", ["D04"])
def _(c):
    sn = nom_ecrit_e(c.Pn, c.casse)
    return ([M(f"{c.Q} {c.S1}", 0, "complet", nom=c.S1, prenom=c.Q),
             " est venue. "] + _virgule(c, c.S1, c.Pn, 1)
            + [" est suivi. ", M(f"Mme {sn}", 2, "patronyme", nom=sn),
               " revient."], [])


# -- cas de base de #758 et écritures de la virgule --------------------------

@tpl("base_virgule", "deux_personnes", [])
def _(c):
    return ([M(f"{c.Q} {c.S1}", 0, "complet", nom=c.S1, prenom=c.Q),
             " est venue. "] + _virgule(c, c.S1, c.P, 1) + [" est suivi."], [])


@tpl("base_virgule", "meme_personne", [])
def _(c):
    return ([M(f"{c.P} {c.S1}", 0, "complet", nom=c.S1, prenom=c.P),
             " est venu. "] + _virgule(c, c.S1, c.P, 0) + [" est suivi."], [])


def _forme(nom_variante, sep, prenom=None, minuscules=False):
    @tpl("base_virgule", nom_variante, [], casses=("minuscules",) if minuscules
         else CASSES_ETENDUES)
    def _(c):
        pre = prenom(c) if prenom else c.P
        return ([M(f"{c.Q} {c.S1}", 0, "complet", nom=c.S1, prenom=c.Q),
                 " est venue. "] + _virgule(c, c.S1, pre, 1, sep)
                + [" est suivi."], [])


_forme("saut_de_ligne", ",\n")
_forme("espace_fine_insecable", ", ")
_forme("deux_espaces", ",  ")
_forme("espace_avant_virgule", " , ")
_forme("initiale", ", ", prenom=lambda c: c.P[0] + ".")
_forme("tout_en_minuscules", ", ", prenom=lambda c: c.P.lower(), minuscules=True)


@tpl("base_virgule", "particule_minuscule", [])
def _(c):
    return ([M(f"{c.Q} de {c.S1}", 0, "complet", nom=c.S1, prenom=c.Q),
             " est venue. ", M(f"de {c.S1}", 1, "patronyme", nom=c.S1), ", ",
             M(c.P, 1, "prenom", prenom=c.P), " est suivi."], [])


# -- témoins sans personne ---------------------------------------------------

TEMOINS = ["La MAS, Pierre angulaire est connue.",
           "Établissements : ESAT, Foyer, MAS, SAVS.",
           "Le mas, Pierre sèche se voit encore.",
           "La MAS, Rose des vents ouvre demain."]


def construit_etendu(seed, repetitions=3):
    rng = random.Random(f"{seed}:patronyme_repete_etendu")
    docs = []
    for t in TEMPLATES:
        for ci, casse in enumerate(t["casses"]):
            for rep in range(repetitions):
                pn = rng.choice(PRENOMS_PATRONYMES)
                # Patronyme principal : rotation, pas tirage, pour que le sigle
                # « Mas » figure dans chaque casse de chaque variante qui le
                # prévoit (la sonde l'a trouvé propre à ce cas).
                s1 = t["pool"][(ci * repetitions + rep) % len(t["pool"])]
                s2, s3 = rng.sample(NOMS_AUTRES, 2)
                q = rng.sample(PRENOMS_F, 1)[0]
                p, p2, p3 = rng.sample([x for x in PRENOMS_H if x != pn], 3)
                c = SimpleNamespace(
                    casse=casse, S1=nom_ecrit_e(s1, casse),
                    S2=nom_ecrit_e(s2, casse), S3=nom_ecrit_e(s3, casse),
                    Q=q, P=p, P2=p2, P3=p3, Pn=pn,
                    ACC=rng.choice(PRENOMS_ACCENT),
                    PC=rng.choice(PRENOMS_COMPOSES),
                    PART=(rng.choice(["DE", "LE"]) if casse == "capitales"
                          else rng.choice(["de", "le"])))
                if casse == "minuscules":
                    c.Q, c.P, c.Pn = q.lower(), p.lower(), pn.lower()
                items, indet = t["build"](c)
                texte, mentions = compose(items)
                docs.append({
                    "id": f"pe-{len(docs) + 1:04d}", "text": texte,
                    "groupe": "etendu", "famille": t["famille"],
                    "variante": t["variante"], "casse": casse,
                    "nom1_type": "sigle" if s1 == "Mas" else "ordinaire",
                    "sonde": t["sonde"], "mentions": mentions, "indet": indet,
                })
    for texte in TEMOINS:
        docs.append({"id": f"pe-{len(docs) + 1:04d}", "text": texte,
                     "groupe": "etendu", "famille": "temoin_sans_personne",
                     "variante": "sigle_ou_mot", "casse": "mixte",
                     "nom1_type": "sigle", "sonde": ["T"], "mentions": [],
                     "indet": []})
    return docs


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--seed", type=int, default=42)
    ap.add_argument("--repetitions", type=int, default=None,
                    help="2 par défaut ; 3 avec --etendu")
    ap.add_argument("--etendu", action="store_true",
                    help="corpus étendu P2-426 (autre fichier, autres champs)")
    ap.add_argument("--out", required=True)
    a = ap.parse_args()
    if a.etendu:
        docs = construit_etendu(a.seed, a.repetitions or 3)
    else:
        docs = construit(a.seed, a.repetitions or 2)
    dossier = os.path.dirname(os.path.abspath(a.out))
    os.makedirs(dossier, exist_ok=True)
    with open(a.out, "w", encoding="utf-8") as f:
        for d in docs:
            f.write(json.dumps(d, ensure_ascii=False) + "\n")
    comptes = {}
    for d in docs:
        cle = d["famille"] if a.etendu else d["groupe"]
        comptes[cle] = comptes.get(cle, 0) + 1
    print(f"{len(docs)} documents : {comptes}")


if __name__ == "__main__":
    main()
