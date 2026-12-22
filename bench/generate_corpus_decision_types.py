#!/usr/bin/env python3
"""Second corpus indépendant : les autres types de données (P2-910).

Établissement, téléphone, courriel, date de naissance, NIR, IBAN. Même
méthode que P2-892 : phrases et écritures arrêtées avant d'ouvrir les
détecteurs, aucun document trié, témoin de même style. Tout est synthétique :
établissements et communes inventés, téléphones pris dans les plages que
l'Arcep réserve à la fiction, courriels sous `example.*`, clés calculées.

Trois fichiers par graine : écritures ordinaires (secrétaire, infirmier,
éducateur), écritures rares (comptées à part) et témoin sans donnée. Les
documents i des trois fichiers suivent le même gabarit.

    python3 bench/generate_corpus_decision_types.py --n 400 --seed 42 \
        --out-dir bench/flou

Ne pas retoucher ce fichier après la première mesure : les empreintes sont
écrites dans `agent/specs/P2-910.md`.
"""
import argparse
import hashlib
import json
import random
import re
import unicodedata
from pathlib import Path

TYPES = ["etablissement", "telephone", "courriel", "date_naissance", "nir", "iban"]

# Noms propres et communes inventés.
ENSEIGNES = [
    "Les Glycines", "Les Tilleuls", "La Roseraie", "Les Mésanges", "Le Clos Joli",
    "Les Trois Sources", "La Maison Bleue", "Les Aubépines", "Le Verger",
    "Les Coquelicots",
]
SAINTS = ["Saint-Aubrin", "Sainte-Odile", "Saint-Martinet", "Sainte-Verane"]
COMMUNES = [
    "Val-Martinet", "Saint-Aubrin-le-Haut", "Courcelle-les-Ormes",
    "Mont-Ravier", "Blancheroche-sur-Ognelle",
]
PRENOMS = [
    "camille", "thomas", "sarah", "julien", "nadia", "olivier", "hélène",
    "karim", "élodie", "françois", "léa", "benoît",
]
NOMS = [
    "vasseur", "lambert", "diallo", "perrin", "garnier", "benali", "morel",
    "lefèvre", "roux", "colin", "marchal", "noël",
]
DOMAINES = [
    "ch-valmartinet.example.org", "lesglycines.example.com",
    "association-tilleuls.example.org", "example.net", "example.com",
]
SERVICES = ["accueil", "secretariat", "direction", "compta", "infirmerie"]
RACINES_TEL = ["019900", "026191", "035301", "046571", "053649", "063998"]
MOIS = [
    "janvier", "février", "mars", "avril", "mai", "juin", "juillet", "août",
    "septembre", "octobre", "novembre", "décembre",
]


def sans_accent(s):
    return unicodedata.normalize("NFD", s).encode("ascii", "ignore").decode()


def etablissement(rng, rare):
    e, s, c = rng.choice(ENSEIGNES), rng.choice(SAINTS), rng.choice(COMMUNES)
    if not rare:
        return rng.choice([
            f"EHPAD {e}", f"foyer {e}", f"IME {e}", f"ESAT {e}",
            f"MAS {e}", f"résidence autonomie {e}", f"clinique {s}",
            f"hôpital de {c}", f"centre hospitalier de {c}",
            f"Centre hospitalier de {c}", f"CH de {c}", f"SSIAD de {c}",
            f"maison de santé de {c}", f"collège de {c}", f"CCAS de {c}",
        ])
    return rng.choice([
        e, f"EHPAD « {e} »", f"ehpad {e.lower()}", f"FOYER {e.upper()}",
        f"E.H.P.A.D. {e}", f"C.H. de {c}", f"hosto de {c}",
        f"Ehpad de {c}", f"{e} ({c})", f"établissement {e}",
    ])


def telephone(rng, rare):
    n = rng.choice(RACINES_TEL) + f"{rng.randrange(10000):04d}"
    paires = [n[i:i + 2] for i in range(0, 10, 2)]
    inter = [n[1]] + paires[1:]
    if not rare:
        return rng.choice([
            " ".join(paires), n, ".".join(paires), "+33 " + " ".join(inter),
        ])
    return rng.choice([
        "-".join(paires), "+33 (0)" + " ".join(inter), "0033 " + " ".join(inter),
        f"{n[:2]} {n[2:4]} {n[4:6]} {n[6:]}", "/".join([paires[0], "".join(paires[1:])]),
        f"{n[:4]} {n[4:7]} {n[7:]}",
    ])


def courriel(rng, rare):
    p, n, d = rng.choice(PRENOMS), rng.choice(NOMS), rng.choice(DOMAINES)
    pa, na = sans_accent(p), sans_accent(n)
    if not rare:
        return rng.choice([
            f"{pa}.{na}@{d}", f"{pa[0]}.{na}@{d}", f"{pa}{na}@{d}",
            f"{rng.choice(SERVICES)}@{d}", f"{pa}-{na}{rng.randint(1, 99)}@{d}",
        ])
    return rng.choice([
        f"{p}.{n}@{d}", f"{pa}.{na}@{d}".upper(), f"{pa}.{na} [at] {d}",
        f"{pa}.{na} (arobase) {d}", f"{pa}.{na} @ {d}", f"{pa}_{na}+suivi@{d}",
    ])


def date_naissance(rng, rare):
    j, m, a = rng.randint(1, 28), rng.randint(1, 12), rng.randint(1928, 2019)
    if not rare:
        return rng.choice([
            f"{j:02d}/{m:02d}/{a}", f"{j} {MOIS[m - 1]} {a}",
            f"{j:02d}/{m:02d}/{a % 100:02d}", f"{j:02d}.{m:02d}.{a}",
        ])
    return rng.choice([
        f"1er {MOIS[m - 1]} {a}", f"{a}-{m:02d}-{j:02d}", f"{j:02d}-{m:02d}-{a}",
        f"{j} {MOIS[m - 1]} {a % 100:02d}", f"{j:02d} {m:02d} {a}",
        f"{j}/{m}/{a}", f"{j} {MOIS[m - 1].upper()} {a}",
    ])


def nir(rng, rare):
    sexe, an, mois = rng.choice("12"), f"{rng.randrange(100):02d}", f"{rng.randint(1, 12):02d}"
    corse = rare and rng.random() < 0.3
    dep = rng.choice(["2A", "2B"]) if corse else rng.choice(["25", "39", "70", "90", "69", "75"])
    commune, ordre = f"{rng.randint(1, 500):03d}", f"{rng.randint(1, 999):03d}"
    corps = sexe + an + mois + dep + commune + ordre
    valeur = int(corps.replace("2A", "19").replace("2B", "18"))
    cle = f"{97 - valeur % 97:02d}"
    g = [sexe, an, mois, dep, commune, ordre]
    if not rare:
        return rng.choice([
            " ".join(g + [cle]), corps + cle, " ".join(g) + " " + cle,
            corps + " " + cle,
        ])
    return rng.choice([
        ".".join(g + [cle]), "-".join(g + [cle]), corps, " ".join(g),
        " ".join(g) + " / " + cle, f"{' '.join(g)} ({cle})",
    ])


def iban(rng, rare):
    bban = "".join(str(rng.randrange(10)) for _ in range(23))
    # FR = 15 27 ; clé mod 97 (ISO 7064).
    cle = f"{98 - int(bban + '152700') % 97:02d}"
    s = "FR" + cle + bban
    groupes = [s[i:i + 4] for i in range(0, len(s), 4)]
    if not rare:
        return rng.choice([" ".join(groupes), s])
    return rng.choice([
        "-".join(groupes), ".".join(groupes), " ".join(groupes).lower(),
        f"{s[:4]} {s[4:9]} {s[9:14]} {s[14:25]} {s[25:]}", "  ".join(groupes),
    ])


FABRIQUES = {
    "E": ("etablissement", etablissement), "T": ("telephone", telephone),
    "C": ("courriel", courriel), "D": ("date_naissance", date_naissance),
    "N": ("nir", nir), "I": ("iban", iban),
}

# (famille, genre, texte). {E} {T} {C} {D} {N} {I}, suffixe 2 pour une
# seconde valeur. L'article devant {E} est évité ou neutre : « à {E} ».
GABARITS = [
    ("sante", "transmission", "Relève du soir. La patiente de la chambre 12, née le {D}, revient demain. Sa fille reste joignable au {T}."),
    ("sante", "transmission", "Entrée de ce matin : monsieur de la chambre 4, date de naissance {D}. Provenance : {E}. Traitement à vérifier."),
    ("sante", "courrier", "Cher confrère,\nje vous adresse ce patient né le {D}, suivi jusqu'ici à {E}. Vous pouvez me joindre au {T} ou à {C}."),
    ("sante", "courrier", "Objet : demande de compte rendu\nPatiente : née le {D}\nNuméro de sécurité sociale : {N}\nMerci de répondre à {C}."),
    ("sante", "mail", "Bonjour,\nla famille n'a pas reçu le courrier. Leur numéro est le {T}, et le mail {C}. Peux-tu renvoyer ?"),
    ("sante", "mail", "Salut, pour l'admission de lundi il me manque la carte vitale. J'ai noté {N} de mémoire du patient, à confirmer avec {E}."),
    ("sante", "planning", "Rappels du matin\n09h00 appeler {E} au {T}\n10h30 pharmacie\n11h00 faxer l'ordonnance."),
    ("sante", "reunion", "Synthèse : retour à domicile envisagé depuis {E}. Le médecin traitant répond au {T}. Dossier administratif : {N}."),
    ("sante", "fiche", "Fiche patient\nNé(e) le : {D}\nSécu : {N}\nTél. : {T}\nCourriel : {C}"),
    ("sante", "transmission", "Appel de l'infirmière libérale à 16 h, rappeler au {T}. Elle propose aussi {C} pour les ordonnances."),
    ("medico_social", "transmission", "Cahier de liaison : sortie avec deux résidents de {E}. En cas de retard, prévenir au {T}."),
    ("medico_social", "courrier", "Madame, Monsieur,\nvotre proche, né le {D}, est admis à {E} à compter du mois prochain. Contact : {T}."),
    ("medico_social", "courrier", "À la maison départementale : demande de renouvellement. Bénéficiaire née le {D}, NIR {N}, accueillie à {E}."),
    ("medico_social", "mail", "Coucou,\nl'éducateur référent change de numéro : {T}. Son adresse reste {C}. Bonne soirée."),
    ("medico_social", "mail", "Bonjour,\nle remboursement du séjour est à verser sur le compte {I}. La demande vient de {E}."),
    ("medico_social", "reunion", "Projet personnalisé. Personne accompagnée née le {D}. Stage prévu à {E} en mars. Retour attendu sur {C}."),
    ("medico_social", "planning", "Transport\n8 h départ de {E}\n17 h retour\nChauffeur : {T}"),
    ("medico_social", "fiche", "Fiche d'urgence\nDate de naissance : {D}\nN° SS : {N}\nPersonne à prévenir : {T}\nÉtablissement : {E}"),
    ("medico_social", "courrier", "Virement de l'allocation : merci d'utiliser l'IBAN {I}. Toute question à {C}."),
    ("medico_social", "transmission", "Le jeune (DDN {D}) a oublié son traitement à {E}. Quelqu'un passe le récupérer."),
    ("juridique", "courrier", "Maître,\nmon client, né le {D}, conteste la facture émise par {E}. Je reste joignable au {T}."),
    ("juridique", "courrier", "Attestation\nJe soussignée, née le {D}, certifie avoir travaillé à {E} pendant trois ans."),
    ("juridique", "mail", "Bonjour,\nle règlement des honoraires se fait sur {I}. Envoyez l'avis à {C}."),
    ("juridique", "fiche", "État civil du demandeur\nnaissance : {D}\nsécurité sociale : {N}\ncompte : {I}"),
    ("juridique", "mail", "Note : le greffe a rappelé, numéro direct {T}. Le tuteur écrit depuis {C}."),
    ("juridique", "courrier", "Mise en demeure adressée à {E}. Le solde est attendu sur le compte {I} sous quinze jours."),
    ("juridique", "reunion", "Entretien au cabinet. La personne protégée ({D}) réside à {E}. Curateur joignable au {T2} ou au {T}."),
    ("juridique", "planning", "Agenda\nlundi : appeler le {T}\nmardi : virement vers {I}\njeudi : visite à {E}"),
    ("rh", "courrier", "Objet : embauche\nSalarié né le {D}\nNIR : {N}\nRIB : {I}\nAffectation : {E}"),
    ("rh", "courrier", "Bienvenue à {E}. Votre identifiant de paie sera créé à partir de votre numéro {N}. Question ? {C}"),
    ("rh", "mail", "Bonjour à tous,\nla nouvelle collègue arrive lundi. Son portable : {T}. Son mail provisoire : {C}."),
    ("rh", "mail", "Peux-tu mettre à jour le RIB ? Le nouveau est {I}, l'ancien était {I2}. Merci."),
    ("rh", "reunion", "Comité d'équipe : remplacement demandé par {E}. Envoyer les candidatures à {C} avant vendredi."),
    ("rh", "planning", "Astreintes\nsemaine 12 : {T}\nsemaine 13 : {T2}\nLieu de prise de poste : {E}"),
    ("rh", "fiche", "Dossier agent\nDate de naissance : {D}\nNuméro INSEE : {N}\nTéléphone : {T}\nMail : {C}\nIBAN : {I}"),
    ("rh", "transmission", "Arrêt prolongé : le certificat est à envoyer à {C}. La caisse demande le numéro {N}."),
    ("rh", "mail", "Il demande une attestation pour {E}. Sa date de naissance est le {D}, son numéro de poste change aussi."),
    ("sante", "courrier", "Compte rendu de sortie. Patient né le {D}, hospitalisé à {E} du 3 au 9 du mois. Suivi à prévoir."),
]

# Le témoin reçoit des désignations sans donnée personnelle, dont des nombres
# ordinaires (dates de réunion, postes, références).
GENERIQUES = {
    "E": ["la structure d'accueil", "l'établissement partenaire", "un service voisin"],
    "T": ["poste 4312", "standard", "numéro affiché à l'accueil"],
    "C": ["l'adresse du service", "la messagerie interne", "l'accueil du service"],
    "D": ["14/03/2026", "12 janvier 2027", "même jour que la réunion"],
    "N": ["dossier 2026-00418", "numéro inscrit au registre", "référence 45 12 087"],
    "I": ["compte habituel de la structure", "bon de commande 4500 1287 3345", "référence 2026/0042/17"],
}


def document(gabarit, rng, variante):
    """Assemble le texte et relève les offsets au fil de l'écriture."""
    texte, entites = "", []
    for i, morceau in enumerate(re.split(r"\{([ETCDNI]2?)\}", gabarit)):
        if i % 2 == 0:
            texte += morceau
            continue
        cle = morceau[0]
        if variante == "temoin":
            texte += rng.choice(GENERIQUES[cle])
            continue
        type_, fabrique = FABRIQUES[cle]
        valeur = fabrique(rng, variante == "rare")
        entites.append({"type": type_, "start": len(texte),
                        "end": len(texte) + len(valeur)})
        texte += valeur
    return texte, entites


def generer(n, seed, variante="ordinaire"):
    ordre = random.Random(seed)
    indices = [i % len(GABARITS) for i in range(n)]
    ordre.shuffle(indices)
    rng = random.Random(f"{seed}-{variante}")
    docs = []
    for i, k in enumerate(indices):
        famille, genre, gabarit = GABARITS[k]
        texte, entites = document(gabarit, rng, variante)
        docs.append({"id": i, "famille": famille, "genre": genre,
                     "gabarit": k, "text": texte, "entities": entites})
    return docs


def ecrire(docs, chemin):
    contenu = "".join(json.dumps(d, ensure_ascii=False) + "\n" for d in docs)
    chemin.write_bytes(contenu.encode("utf-8"))
    return hashlib.sha256(contenu.encode("utf-8")).hexdigest()


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--n", type=int, default=400)
    ap.add_argument("--seed", type=int, default=42)
    ap.add_argument("--out-dir", default="bench/flou")
    args = ap.parse_args()
    dossier = Path(args.out_dir)
    dossier.mkdir(parents=True, exist_ok=True)
    for variante in ("ordinaire", "rare", "temoin"):
        chemin = dossier / f"corpus_types_{variante}_{args.seed}.jsonl"
        print(ecrire(generer(args.n, args.seed, variante), chemin), chemin)


if __name__ == "__main__":
    main()
