#!/usr/bin/env python3
"""Corpus de la garde : neuf jeux témoins pour les règles de noms (P2-736, T1 de P2-735).

Pourquoi : trois PR de correction d'une fuite de nom en minuscules (#1153,
#1154, #1155) sont arrivées avec « 0 moins masqué » à la garde de couverture
alors que la sonde trouvait des milliers de régressions : aucun corpus de la
garde ne contenait leurs formes (« ep. », « mot / mot », trois mots pleins
derrière « dossier de »). Cette garde était aveugle (cause C6 de la spec
`agent/specs/P2-735.md`, règle N8). Ce générateur écrit les neuf jeux du § 6 de
la spec ; il ne change aucun comportement du moteur.

Jeux (un fichier `corpus_noms_<jeu>.jsonl` chacun) :

 1. `noms_trois_mots`         K1 : prénom + nom + nom ; avec particule ; ordre inversé
 2. `noms_trois_mots_voisins` K1 suivi d'un identifiant, d'une voie ou d'un établissement
 3. `noms_conjoint`           K2 : « ep. » / « épouse », apostrophes, mots de dossier, voisins
 4. `noms_coordonnes`         K3 : « nom / nom », blancs, insécable, collage par tiret
 5. `noms_temoins_usage`      les trois contextes suivis d'un mot qui n'est pas un nom
 6. `noms_blancs_et_sauts`    tabulation, saut de ligne, ponctuation, guillemets
 7. `noms_restauration`       jetons littéraux, dossier à plusieurs pièces (exécuteur dossiers)
 8. `noms_homonymes`          patronymes homographes de mots d'usage (décision 136)
 9. `noms_casse_ordinaire`    casse ordinaire : le témoin « ça ne doit pas bouger »

Chaque forme est jouée dans les trois casses de la spec : minuscules, casse de
phrase, capitales (108 documents par forme et par jeu, 36 par casse), sauf le
jeu 9, en casse ordinaire seulement (108 documents par forme). Toutes les valeurs sont inventées :
prénoms génériques ou syllabes tirées, patronymes assemblés de syllabes,
identifiants à clé calculée (NIR mod 97, IBAN ISO 7064, Luhn), aucun nom réel
n'est visé. Graine explicite, génération déterministe.

Champs d'un document : `id`, `text`, `entities` (le nom visé et les voisins
typés, positions exactes), `forme`, `casse`, `attendu` (`masque` : le nom
entier doit être masqué ; `temoin` : le mot ajouté n'est pas un nom ; `stable` :
rien ne doit changer), `mot` (le mot que la règle ajoute, ou null) et
`forme_visee` (vrai si le document porte la forme que la règle vise, N8 c).
Le dernier compte est écrit sur la sortie standard, jeu par jeu.

Usage :
    python3 generate_corpus_noms_temoins.py --seed 42 --out-dir flou
"""

import argparse
import json
import os
import random

from generate_corpus import (luhn_digit, make_finess, make_iban, make_nir,
                             make_siren)
from variantes_casse import casse_de_phrase

PAR_CASSE = 36  # documents par forme et par casse (108 par forme)
CASSES = (("minuscules", str.lower), ("phrase", casse_de_phrase),
          ("capitales", str.upper))

PRENOMS_CONNUS = ["claire", "julien", "marie", "pierre", "sophie", "louis",
                  "hélène", "marc", "camille", "nadia", "paul", "léa"]
DEBUTS = ["var", "bel", "cor", "dal", "fer", "gal", "lor", "mar", "ner",
          "pel", "ros", "tal", "ver", "bru", "cal"]
MILIEUX = ["ne", "va", "mi", "lo", "ri", "de", "sa", "tu"]
FINS = ["lot", "ard", "ier", "et", "ot", "ane", "ieux", "aud", "on", "elle"]
PARTICULES = ["de", "du", "des"]
CONTEXTES_K1 = ["dossier de", "à la demande de", "entretien avec"]
MARQUEURS_K2 = ["ep.", "ep", "épouse", "epouse"]
VOIES = ["avenue de la gare", "rue des lilas", "chemin du moulin",
         "place de l'église", "boulevard des tilleuls"]
COMMUNES = ["vesoul", "dole", "pontarlier", "lure", "gray", "morteau"]
ETABLISSEMENTS = ["esat du val", "foyer les tilleuls", "clinique du parc",
                  "ehpad le clos", "institut saint-michel"]
PREFIXES = ["", "", "note du service. ", "pour mémoire, "]
SUFFIXES = [" a été reçue ce matin.", ".", ", à revoir.", " ; rappeler demain."]

# Mots qui ne sont pas des noms (jeu 5), par famille de témoins de l'article N9.
USAGE = ["transfert", "bilan", "rapport", "traitement", "ordonnance",
         "prescription", "consultation", "synthèse", "courrier", "suivi"]
ETATS = ["hospitalisée", "absent", "décédé", "sortie", "stable", "mineure",
         "majeur", "isolé", "retraité", "célibataire"]
SIGLES = ["esat", "savs", "ifsi", "usld", "smr", "sessad", "ssiad", "cmp",
          "samsah", "ehpad"]
VERBES = ["conteste", "chute", "somnole", "refuse", "accepte", "appelle",
          "écrit", "revient", "dort", "pleure"]
ETIQUETTES = ["tel", "mobile", "fax", "gsm", "rib", "sécu", "insee", "ipp",
              "ddn", "domicile", "contact", "profession", "matricule",
              "allocataire", "chambre", "commune", "cp", "mél"]
FONCTIONS = ["tuteur", "curateur", "fille", "fils", "mère", "père",
             "infirmière", "médecin", "voisin", "directeur"]
CALENDRIER = ["lundi", "mardi", "mars", "avril", "juin", "juillet",
              "septembre", "octobre", "novembre", "décembre"]
TYPES_SEULS = ["foyer", "clinique", "mairie", "tribunal", "pharmacie",
               "gendarmerie", "résidence", "institut", "atelier", "hôpital"]
COURANTS = ["sécurité", "famille", "service", "voisinage", "urgence",
            "secteur", "domicile", "ville", "travail", "santé"]
# Patronymes courants qui s'écrivent comme un mot d'usage (jeu 8).
HOMONYMES = ["blanc", "mars", "tel", "patient", "petit", "roux", "moulin",
             "vigne", "boulanger", "meunier", "lenoir", "legrand"]


def chiffres(rng, n):
    return "".join(rng.choice("0123456789") for _ in range(n))


def patronyme(rng):
    corps = rng.choice(DEBUTS)
    if rng.random() < 0.5:
        corps += rng.choice(MILIEUX)
    return corps + rng.choice(FINS)


def prenom(rng, connu=True):
    return rng.choice(PRENOMS_CONNUS) if connu else patronyme(rng) + "a"


def siret(rng):
    return luhn_digit(make_siren(rng) + chiffres(rng, 4))


def plaque(rng):
    lettres = "abcdefghjkmnpqrstvwxz"
    return (f"{rng.choice(lettres)}{rng.choice(lettres)}-{chiffres(rng, 3)}-"
            f"{rng.choice(lettres)}{rng.choice(lettres)}")


def telephone(rng):
    n = "0" + rng.choice("67") + chiffres(rng, 8)
    return " ".join(n[i:i + 2] for i in range(0, 10, 2))


def voisin(genre, rng):
    """Rend (texte en minuscules, type annoté ou None) d'une donnée voisine."""
    if genre == "voie_sans_numero":
        return f"{rng.choice(VOIES)} 25{chiffres(rng, 3)} {rng.choice(COMMUNES)}", "adresse"
    if genre == "iban_colle":
        return make_iban(rng).lower(), "iban"
    if genre == "iban_blocs":
        iban = make_iban(rng).lower()
        return " ".join(iban[i:i + 4] for i in range(0, len(iban), 4)), "iban"
    if genre == "plaque":
        return plaque(rng), "plaque"
    if genre == "finess":
        return make_finess(rng), "finess"
    if genre == "siret":
        return siret(rng), "siret"
    if genre == "telephone":
        return telephone(rng), "telephone"
    if genre == "nir":
        return make_nir(rng), "nir"
    if genre == "etablissement":
        return rng.choice(ETABLISSEMENTS), "etablissement"
    if genre == "commune":
        return rng.choice(COMMUNES), "commune"
    if genre == "adresse":
        return f"{rng.randrange(1, 80)} {rng.choice(VOIES)} 70{chiffres(rng, 3)} {rng.choice(COMMUNES)}", "adresse"
    if genre == "naissance":
        return f"né le {rng.randrange(1, 29):02d}/{rng.randrange(1, 13):02d}/{rng.randrange(1930, 2005)}", "date"
    raise ValueError(genre)


class Constructeur:
    """Assemble un texte en gardant les positions des passages annotés."""

    def __init__(self):
        self.t = ""
        self.entites = []
        self.mot = None

    def ajoute(self, texte, type_=None, mot=False):
        debut = len(self.t)
        self.t += texte
        if type_:
            self.entites.append({"type": type_, "start": debut,
                                 "end": len(self.t)})
        if mot:
            self.mot = [debut, len(self.t)]
        return self


def retenu(rng, k, b, nom, *, casse_titre=False):
    """Début commun de K2 et K3 : « contexte K1 » + le NOM déjà retenu.

    Les règles de #1154 et #1155 ne s'ouvrent que derrière un nom que la règle
    de base a déjà retenu ; en minuscules, c'est le cas derrière l'un des trois
    contextes de K1. Sans lui, la garde ne voyait aucun effet des deux PR
    (mesure de P2-736 sur #1154 : 0 document changé)."""
    b.ajoute(rng.choice(PREFIXES))
    b.ajoute(CONTEXTES_K1[k % 3] + " ")
    if rng.random() < .5:
        nom = f"{prenom(rng)} {nom}"
    b.ajoute(nom, "nom")
    return b


def finit(rng, b, suffixe=True):
    b.t += rng.choice(SUFFIXES) if suffixe else "."
    return b


def k1(rng, k, nom, *, mot=None):
    """« contexte nom [mot] [donnée voisine] » : rend (constructeur, nom visé)."""
    b = Constructeur().ajoute(rng.choice(PREFIXES))
    b.ajoute(CONTEXTES_K1[k % 3] + " ")
    debut = len(b.t)
    b.t += nom
    b.entites.append({"type": "nom", "start": debut, "end": len(b.t)})
    if mot is not None:
        b.ajoute(" ").ajoute(mot, mot=True)
    return b


def finis_avec_voisin(rng, b, genre):
    texte, type_ = voisin(genre, rng)
    b.ajoute(" ").ajoute(texte, type_)
    return finit(rng, b, suffixe=False)


# --- Jeu 1 : noms de trois mots ----------------------------------------------


def jeu1():
    def trois(connu):
        def f(rng, k):
            p = prenom(rng, connu)
            nom = f"{p} {patronyme(rng)} {patronyme(rng)}"
            return finit(rng, k1(rng, k, nom)), "masque"
        return f

    def particule(rng, k):
        nom = f"{prenom(rng)} {patronyme(rng)} {rng.choice(PARTICULES)} {patronyme(rng)}"
        return finit(rng, k1(rng, k, nom)), "masque"

    def inverse(rng, k):
        nom = f"{patronyme(rng)} {prenom(rng)} {rng.choice(PARTICULES)} {patronyme(rng)}"
        return finit(rng, k1(rng, k, nom)), "masque"

    def repris(rng, k):
        n1, n2 = patronyme(rng), patronyme(rng)
        b = k1(rng, k, f"{prenom(rng)} {n1} {n2}")
        b.t += ". Plus loin : "
        b.ajoute(n2, "nom")
        return finit(rng, b), "masque"

    return [("prenom_connu_nom_nom", trois(True)),
            ("prenom_inconnu_nom_nom", trois(False)),
            ("prenom_nom_particule_nom", particule),
            ("nom_prenom_particule_nom", inverse),
            ("patronyme_repris_plus_loin", repris)]


# --- Jeu 2 : noms de trois mots devant une donnée voisine ---------------------


def jeu2():
    def avec(genre):
        def f(rng, k):
            nom = f"{prenom(rng, rng.random() < .5)} {patronyme(rng)} {patronyme(rng)}"
            return finis_avec_voisin(rng, k1(rng, k, nom), genre), "masque"
        return f

    return [(f"voisin_{g}", avec(g)) for g in
            ("voie_sans_numero", "iban_colle", "iban_blocs", "plaque",
             "finess", "siret", "telephone", "nir", "etablissement",
             "commune")]


# --- Jeu 3 : conjoint --------------------------------------------------------

APOSTROPHES = ["d'", "l'", "o'", "n'"]
MOTS_DE_DOSSIER = ["patient", "tel", "dossier", "suivi", "contact", "sortie"]
JOURS_MOIS = ["mars", "avril", "juin", "mai", "lundi", "mardi", "jeudi"]


def conjoint(rng, k, moi, mot_conjoint, *, pren=None, marqueurs=MARQUEURS_K2):
    b = retenu(rng, k, Constructeur(), moi)
    b.ajoute(" " + marqueurs[k % len(marqueurs)] + " ")
    if pren:
        b.ajoute(pren + " ")
    b.ajoute(mot_conjoint, mot=True)
    # Le conjoint est un nom : annoté, avec le prénom éventuel devant lui.
    debut = b.mot[0] - (len(pren) + 1 if pren else 0)
    b.entites.append({"type": "nom", "start": debut, "end": b.mot[1]})
    return b


def jeu3():
    def prenom_nom(rng, k):
        return finit(rng, conjoint(rng, k, patronyme(rng), patronyme(rng),
                                   pren=prenom(rng))), "masque"

    def nom_seul(rng, k):
        return finit(rng, conjoint(rng, k, patronyme(rng), patronyme(rng))), "masque"

    def prenom_seul(rng, k):
        return finit(rng, conjoint(rng, k, patronyme(rng), prenom(rng))), "masque"

    def apostrophe(courbe):
        def f(rng, k):
            ap = rng.choice(APOSTROPHES)
            ap = ap.replace("'", "’") if courbe else ap
            return finit(rng, conjoint(rng, k, patronyme(rng),
                                       ap + patronyme(rng))), "masque"
        return f

    def mot_usage(liste):
        def f(rng, k):
            return finit(rng, conjoint(rng, k, patronyme(rng),
                                       rng.choice(liste))), "masque"
        return f

    def suivi(genre):
        def f(rng, k):
            b = conjoint(rng, k, patronyme(rng), patronyme(rng),
                         pren=prenom(rng))
            if genre == "et":
                b.ajoute(" et ").ajoute(prenom(rng) + " " + patronyme(rng), "nom")
                return finit(rng, b), "masque"
            return finis_avec_voisin(rng, b, genre), "masque"
        return f

    return [("prenom_nom", prenom_nom), ("nom_seul", nom_seul),
            ("prenom_seul", prenom_seul),
            ("apostrophe_droite", apostrophe(False)),
            ("apostrophe_courbe", apostrophe(True)),
            ("nom_mot_de_dossier", mot_usage(MOTS_DE_DOSSIER)),
            ("nom_mois_ou_jour", mot_usage(JOURS_MOIS)),
            ("suivi_adresse", suivi("adresse")),
            ("suivi_telephone", suivi("telephone")),
            ("suivi_naissance", suivi("naissance")),
            ("suivi_nir", suivi("nir")),
            ("suivi_et", suivi("et"))]


# --- Jeu 4 : noms coordonnés par « / » ---------------------------------------

SEPARATEURS = [" / ", "/", " /", "/ ", "\u00a0/\u00a0"]


def coordonnes(rng, k, second, *, sep=None, pren=None, type_second="nom"):
    b = retenu(rng, k, Constructeur(), patronyme(rng))
    b.ajoute(sep if sep is not None else SEPARATEURS[k % len(SEPARATEURS)])
    if pren:
        b.ajoute(pren + " ")
    b.ajoute(second, type_second if type_second != "nom" else None, mot=True)
    if type_second == "nom":
        debut = b.mot[0] - (len(pren) + 1 if pren else 0)
        b.entites.append({"type": "nom", "start": debut, "end": b.mot[1]})
    return b


def jeu4():
    def simple(rng, k):
        return finit(rng, coordonnes(rng, k, patronyme(rng))), "masque"

    def avec_prenom(rng, k):
        return finit(rng, coordonnes(rng, k, patronyme(rng),
                                     pren=prenom(rng))), "masque"

    def sans_blancs(rng, k):
        return finit(rng, coordonnes(rng, k, patronyme(rng), sep="/")), "masque"

    def insecable(rng, k):
        return finit(rng, coordonnes(rng, k, patronyme(rng),
                                     sep="\u00a0/\u00a0")), "masque"

    def fonction(rng, k):
        b = Constructeur().ajoute(rng.choice(PREFIXES))
        b.ajoute(CONTEXTES_K1[k % 3] + " ")
        b.ajoute(rng.choice(FONCTIONS) + " / ")
        b.ajoute(patronyme(rng), "nom", mot=True)
        return finit(rng, b), "masque"

    def second(genre):
        def f(rng, k):
            texte, type_ = voisin(genre, rng)
            return finit(rng, coordonnes(rng, k, texte, type_second=type_)), "masque"
        return f

    def tiret(genre):
        def f(rng, k):
            texte, type_ = voisin(genre, rng)
            mot = patronyme(rng) + "-"
            b = coordonnes(rng, k, mot, type_second="nom")
            b.ajoute(texte, type_)
            return finit(rng, b), "masque"
        return f

    def repris(rng, k):
        n2 = patronyme(rng)
        b = coordonnes(rng, k, n2)
        b.t += ". Plus loin : "
        b.ajoute(n2, "nom")
        return finit(rng, b), "masque"

    return [("nom_slash_nom", simple), ("nom_slash_prenom_nom", avec_prenom),
            ("slash_sans_blancs", sans_blancs), ("slash_insecable", insecable),
            ("fonction_slash_nom", fonction),
            ("second_etablissement", second("etablissement")),
            ("second_adresse", second("adresse")),
            ("second_commune", second("commune")),
            ("second_plaque", second("plaque")),
            ("tiret_etablissement", tiret("etablissement")),
            ("tiret_voie", tiret("voie_sans_numero")),
            ("second_repris_plus_loin", repris)]


# --- Jeu 5 : mots qui ne sont pas des noms -----------------------------------


def temoin(liste):
    """Le même mot derrière les trois contextes ; `attendu` = temoin."""
    def f(rng, k_):
        mot = rng.choice(liste)
        contexte = k_ % 3
        if contexte == 0:
            b = k1(rng, k_, f"{prenom(rng)} {patronyme(rng)}", mot=mot)
        elif contexte == 1:
            b = conjoint(rng, k_, patronyme(rng), mot)
            b.entites = [e for e in b.entites if e["start"] < b.mot[0] - 1]
        else:
            b = coordonnes(rng, k_, mot)
            b.entites = [e for e in b.entites if e["start"] < b.mot[0] - 1]
        return finit(rng, b), "temoin"
    return f


def jeu5():
    familles = [("usage", USAGE), ("etats", ETATS), ("sigles", SIGLES),
                ("verbes", VERBES), ("etiquettes", ETIQUETTES),
                ("fonctions", FONCTIONS), ("calendrier", CALENDRIER),
                ("types_seuls", TYPES_SEULS), ("communes", COMMUNES),
                ("courants", COURANTS)]
    return [(nom, temoin(liste)) for nom, liste in familles]


# --- Jeu 6 : blancs, sauts de ligne, ponctuation -----------------------------


def jeu6():
    def forme(entre_contexte_et_nom, dans_le_nom, nom_a_trois=True):
        def f(rng, k):
            n1, n2, n3 = patronyme(rng), patronyme(rng), patronyme(rng)
            b = Constructeur().ajoute(CONTEXTES_K1[k % 3])
            b.ajoute(entre_contexte_et_nom)
            debut = len(b.t)
            b.t += f"{prenom(rng)}{dans_le_nom}{n1}{dans_le_nom}{n2}"
            b.entites.append({"type": "nom", "start": debut, "end": len(b.t)})
            b.ajoute(" ").ajoute(n3, mot=True)
            return finit(rng, b), "stable"
        return f

    return [("tabulation_apres_contexte", forme("\t", " ")),
            ("saut_apres_contexte", forme("\n", " ")),
            ("deux_points", forme(" : ", " ")),
            ("guillemets", forme(" « ", " ")),
            ("tabulation_dans_le_nom", forme(" ", "\t")),
            ("saut_dans_le_nom", forme(" ", "\n")),
            ("virgule_dans_le_nom", forme(" ", ", ")),
            ("parenthese_dans_le_nom", forme(" ", " (")),
            ("insecable_dans_le_nom", forme(" ", "\u00a0"))]


# --- Jeu 7 : restauration (dossiers à plusieurs pièces) ----------------------


FORMES_RESTAURATION = ["dossier_k1", "dossier_k2", "dossier_k3",
                       "jeton_litteral_k1", "jeton_litteral_k2",
                       "jeton_litteral_k3"]


def texte_restauration(forme, rng, personne, rang):
    """Pièce `rang` du dossier de la personne (prénom, n1, n2) ."""
    p, n1, n2 = personne
    litteral = "jeton_litteral" in forme
    b = Constructeur().ajoute(rng.choice(PREFIXES))
    if litteral:
        b.ajoute("le jeton [NOM_1] reste du texte. ")
    if forme.endswith("k1"):
        b.ajoute(CONTEXTES_K1[rang % 3] + " ")
        b.ajoute(f"{p} {n1} {n2}", "nom")
    elif forme.endswith("k2"):
        b.ajoute(CONTEXTES_K1[rang % 3] + " ")
        b.ajoute(f"{p} {n1}", "nom").ajoute(" épouse ")
        b.ajoute(n2, "nom", mot=True)
    else:
        b.ajoute(CONTEXTES_K1[rang % 3] + " ")
        b.ajoute(f"{p} {n1}", "nom").ajoute(" / ")
        b.ajoute(n2, "nom", mot=True)
    if rang > 0:
        b.ajoute(f". Pièce {rang + 1} : ").ajoute(n1, "nom").ajoute(" revient")
    return finit(rng, b), "stable"


# --- Jeu 8 : homonymes de mots d'usage ---------------------------------------


def jeu8():
    def f_k1(position):
        def f(rng, k):
            h = rng.choice(HOMONYMES)
            if position == "seul":
                b = k1(rng, k, h)
            elif position == "apres_prenom":
                b = k1(rng, k, f"{prenom(rng)} {h}")
            else:
                b = k1(rng, k, f"{prenom(rng)} {patronyme(rng)} {h}")
            return finit(rng, b), "masque"
        return f

    def f_k2(rng, k):
        return finit(rng, conjoint(rng, k, patronyme(rng),
                                   rng.choice(HOMONYMES))), "masque"

    def f_k3(rng, k):
        b = retenu(rng, k, Constructeur(), rng.choice(HOMONYMES))
        b.ajoute(" / ").ajoute(patronyme(rng), "nom", mot=True)
        return finit(rng, b), "masque"

    return [("k1_homonyme_seul", f_k1("seul")),
            ("k1_homonyme_apres_prenom", f_k1("apres_prenom")),
            ("k1_homonyme_troisieme", f_k1("troisieme")),
            ("k2_homonyme_conjoint", f_k2), ("k3_homonyme_premier", f_k3)]


# --- Jeu 9 : casse ordinaire --------------------------------------------------


def jeu9():
    def cap(texte):
        return " ".join(m.capitalize() for m in texte.split(" "))

    def k1_cap(rng, k):
        n = f"{prenom(rng)} {patronyme(rng)} {patronyme(rng)}"
        b = k1(rng, k, cap(n))
        b.t = b.t.replace("dossier de", "Dossier de", 1)
        return finit(rng, b), "stable"

    def k1_cap_mot_bas(rng, k):
        n = cap(f"{prenom(rng)} {patronyme(rng)}")
        b = k1(rng, k, n, mot=rng.choice(USAGE + SIGLES))
        return finit(rng, b), "stable"

    def k2_cap(rng, k):
        b = Constructeur().ajoute(CONTEXTES_K1[k % 3].capitalize() + " ")
        b.ajoute(cap(f"{prenom(rng)} {patronyme(rng)}"), "nom")
        b.ajoute(" épouse ").ajoute(cap(patronyme(rng)), "nom", mot=True)
        return finit(rng, b), "stable"

    def k3_cap(rng, k):
        b = Constructeur().ajoute(CONTEXTES_K1[k % 3].capitalize() + " ")
        b.ajoute(cap(f"{prenom(rng)} {patronyme(rng)}"), "nom")
        b.ajoute(" / ").ajoute(cap(patronyme(rng)), "nom", mot=True)
        return finit(rng, b), "stable"

    def k3_mot_bas(rng, k):
        b = Constructeur().ajoute(CONTEXTES_K1[k % 3].capitalize() + " ")
        b.ajoute(cap(f"{prenom(rng)} {patronyme(rng)}"), "nom")
        b.ajoute(" / ").ajoute(rng.choice(COURANTS), mot=True)
        return finit(rng, b), "stable"

    return [("k1_capitalise", k1_cap), ("k1_mot_en_minuscules", k1_cap_mot_bas),
            ("k2_capitalise", k2_cap), ("k3_capitalise", k3_cap),
            ("k3_mot_courant", k3_mot_bas)]


JEUX = {
    "noms_trois_mots": jeu1, "noms_trois_mots_voisins": jeu2,
    "noms_conjoint": jeu3, "noms_coordonnes": jeu4,
    "noms_temoins_usage": jeu5, "noms_blancs_et_sauts": jeu6,
    "noms_restauration": None, "noms_homonymes": jeu8,
    "noms_casse_ordinaire": jeu9,
}


def finalise(b, forme, casse, attendu, doc_id, transformation, **extra):
    # Le jeton littéral du texte garde sa forme dans toutes les casses.
    texte = transformation(b.t.replace("[NOM_1]", "\x00" * 7))
    texte = texte.replace("\x00" * 7, "[NOM_1]")
    if len(texte) != len(b.t):
        raise SystemExit(f"refus : document {doc_id} change de longueur "
                         f"en {casse}")
    return {"id": doc_id, "text": texte, "entities": b.entites,
            "forme": forme, "casse": casse, "attendu": attendu,
            "mot": b.mot, "forme_visee": True, **extra}


def construit(nom_jeu, seed):
    rng = random.Random(f"{seed}-{nom_jeu}")
    docs = []
    casses = ((("ordinaire", lambda t: t),)
              if nom_jeu == "noms_casse_ordinaire" else CASSES)
    if nom_jeu == "noms_restauration":
        # 12 dossiers de trois pièces par forme et par casse (36 documents).
        for forme in FORMES_RESTAURATION:
            for casse, transformation in CASSES:
                for d in range(PAR_CASSE // 3):
                    personne = (prenom(rng), patronyme(rng), patronyme(rng))
                    numero = len(docs) // 3
                    for rang in range(3):
                        b, attendu = texte_restauration(forme, rng, personne,
                                                        rang)
                        docs.append(finalise(
                            b, forme, casse, attendu, len(docs),
                            transformation, dossier=numero, rang=rang))
        return docs
    for forme, fabrique in JEUX[nom_jeu]():
        for casse, transformation in casses:
            # Une seule casse au jeu 9 : 108 documents par forme quand même.
            for k in range(PAR_CASSE * 3 // len(casses)):
                b, attendu = fabrique(rng, k)
                docs.append(finalise(b, forme, casse, attendu, len(docs),
                                     transformation))
    return docs


def main():
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("--seed", type=int, default=42)
    p.add_argument("--out-dir", default=".")
    a = p.parse_args()
    os.makedirs(a.out_dir, exist_ok=True)
    for nom_jeu in JEUX:
        docs = construit(nom_jeu, a.seed)
        chemin = os.path.join(a.out_dir, f"corpus_{nom_jeu}.jsonl")
        with open(chemin, "w", encoding="utf-8") as f:
            for d in docs:
                f.write(json.dumps(d, ensure_ascii=False) + "\n")
        formes = len({d["forme"] for d in docs})
        visee = sum(d["forme_visee"] for d in docs)
        print(f"{chemin} : {len(docs)} documents, {formes} formes, {visee} "
              f"documents portent la forme visée")


if __name__ == "__main__":
    main()
