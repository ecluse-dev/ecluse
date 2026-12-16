#!/usr/bin/env python3
"""Banc de déformations de jetons pour la restauration (P2-635, mesure).

Décision 139, point 2 : avant le protocole de la spec P2-399 (§ 5) exécuté par
le mainteneur avec un vrai LLM (P2-636), simuler ici, **sans aucun appel à un
LLM**, les déformations qu'un LLM fait subir aux jetons, et mesurer ce que
`Ecluse.restore` / `Ecluse.restoreAvecRapport` en font.

Chaîne (voir `mesure_deformations_restauration.sh`) :

1. `entree` : fusionne le corpus de référence (`generate_corpus.py`, graine 42)
   et le corpus « patronyme répété » (graine 42, noms et variantes `[NOM_1.2]`)
   en un seul JSONL ;
2. `mesure_deformations_restauration.dart masque` : `Ecluse.redact`, texte
   masqué découpé en segments texte / jeton, table jeton -> valeur ;
3. `cas` (ce module) : pour chaque document masqué et chaque famille, une
   réponse de LLM simulée où **un** jeton tiré au sort (graine 42) est
   déformé, et le texte qu'une restauration parfaite rendrait (`attendu`) ;
   `attendu` vaut `None` quand aucune restauration juste n'existe (jeton
   inventé, jeton d'un autre dossier) : seul un signalement est alors juste ;
4. `mesure_deformations_restauration.dart restaure` puis
   `score_deformations_restauration.py`.

Pourquoi un seul jeton déformé par cas : chaque signalement du rapport se
rapporte alors au jeton déformé (les autres sont recopiés à l'identique), ce
qui permet de classer le cas sans ambiguïté.

Données : synthétiques uniquement (corpus générés). Les fichiers produits
contiennent les valeurs synthétiques de la table ; ils restent des fichiers de
travail (répertoire temporaire), jamais versionnés.
"""

from __future__ import annotations

import argparse
import json
import random
import re
import sys

GRAINE = 42

# Forme d'un jeton posé par `redact` : type, numéro, variante éventuelle.
_JETON = re.compile(r"^\[([A-Z_]+)_([0-9]+)(?:\.([0-9]+))?\]$")

# Traductions plausibles d'un libellé par un LLM anglophone.
_TRADUCTIONS = {
    "NOM": "NAME",
    "PRENOM": "FIRST_NAME",
    "ADRESSE": "ADDRESS",
    "TELEPHONE": "PHONE",
    "DATE_NAISSANCE": "BIRTH_DATE",
    "NIR": "SSN",
    "COMMUNE": "CITY",
    "CODE_POSTAL": "ZIP_CODE",
    "ETABLISSEMENT": "FACILITY",
}


def decompose(jeton: str) -> tuple[str, str, str | None]:
    """(type, numéro, variante) d'un jeton `[TYPE_N]` ou `[NOM_N.K]`."""
    m = _JETON.match(jeton)
    if not m:
        raise ValueError("forme de jeton inattendue")
    return m.group(1), m.group(2), m.group(3)


# --- Familles ---------------------------------------------------------------
#
# Chaque famille reçoit (jeton, valeur, contexte, rng) et rend un dict :
#   rep / att : fragment de réponse / fragment attendu à la place du jeton
#               (att None : aucune restauration juste, signalement exigé) ;
#   forme     : le jeton tel qu'écrit par le « LLM » (jamais une valeur) ;
#   suffixe_rep / suffixe_att : texte ajouté en fin de réponse (déplacement).
# Une famille rend None quand elle ne s'applique pas au jeton tiré.


def f_recopie(j, v, ctx, rng):
    return {"rep": j, "att": v, "forme": j}


def f_casse(j, v, ctx, rng):
    forme = rng.choice([j.lower(), j[0] + j[1:2] + j[2:].lower()])
    return {"rep": forme, "att": v, "forme": forme}


def f_espaces(j, v, ctx, rng):
    t, n, k = decompose(j)
    suite = f"{n}.{k}" if k else n
    forme = rng.choice([f"[ {t}_{suite} ]", f"[{t} _{suite}]", f"[{t} {suite}]"])
    return {"rep": forme, "att": v, "forme": forme}


def f_markdown(j, v, ctx, rng):
    t, n, k = decompose(j)
    suite = f"{n}.{k}" if k else n
    choix = rng.randrange(3)
    if choix == 0:
        forme = "\\[" + t.replace("_", "\\_") + "\\_" + suite + "\\]"
        return {"rep": forme, "att": v, "forme": forme}
    if choix == 1:
        return {"rep": f"**{j}**", "att": f"**{v}**", "forme": j}
    return {"rep": f"`{j}`", "att": f"`{v}`", "forme": j}


def f_crochets_perdus(j, v, ctx, rng):
    forme = j[1:-1]
    return {"rep": forme, "att": v, "forme": forme}


def f_crochet_tronque(j, v, ctx, rng):
    forme = rng.choice([j[:-1], j[1:]])
    return {"rep": forme, "att": v, "forme": forme}


def f_separateur(j, v, ctx, rng):
    t, n, k = decompose(j)
    suite = f"{n}.{k}" if k else n
    sep = rng.choice(["-", ":", "#"])
    forme = f"[{t}{sep}{suite}]"
    return {"rep": forme, "att": v, "forme": forme}


def f_traduit(j, v, ctx, rng):
    t, n, k = decompose(j)
    suite = f"{n}.{k}" if k else n
    forme = f"[{_TRADUCTIONS.get(t, t + '_ID')}_{suite}]"
    return {"rep": forme, "att": v, "forme": forme}


def f_zero_de_tete(j, v, ctx, rng):
    t, n, k = decompose(j)
    suite = f"0{n}.{k}" if k else f"0{n}"
    forme = f"[{t}_{suite}]"
    return {"rep": forme, "att": v, "forme": forme}


def f_deplace(j, v, ctx, rng):
    return {"rep": "", "att": "", "forme": j,
            "suffixe_rep": f" (voir {j})", "suffixe_att": f" (voir {v})"}


def f_duplique(j, v, ctx, rng):
    return {"rep": f"{j}, {j}", "att": f"{v}, {v}", "forme": j}


def f_colle(j, v, ctx, rng):
    # Les blancs voisins sont retirés par `construit` (clé « colle »).
    return {"rep": j, "att": v, "forme": j, "colle": True}


def f_invente(j, v, ctx, rng):
    t, n, k = decompose(j)
    pris = {decompose(x)[1] for x in ctx["table"] if decompose(x)[0] == t}
    numero = int(n) + 7
    while str(numero) in pris:
        numero += 1
    forme = f"[{t}_{numero}]"
    return {"rep": forme, "att": None, "forme": forme}


def f_autre_dossier(j, v, ctx, rng):
    """Jeton recopié d'un autre dossier (conversation mélangée) : de même
    type, pris dans la table du document voisin. S'il existe aussi ici, la
    restauration ne peut que poser la valeur d'une autre personne."""
    t, _, _ = decompose(j)
    autres = sorted(x for x in ctx["table_voisine"] if decompose(x)[0] == t)
    if not autres:
        return None
    forme = rng.choice(autres)
    return {"rep": forme, "att": None, "forme": forme}


def f_variante_inventee(j, v, ctx, rng):
    """`[NOM_1.3]` absent de la table : repli attendu sur `[NOM_1]` (spec
    P2-399 § 3.2), signalé avec parRepli."""
    t, n, k = decompose(j)
    if t != "NOM" or k is not None:
        return None
    pris = {decompose(x)[2] for x in ctx["table"]
            if decompose(x)[:2] == (t, n)}
    var = 3
    while str(var) in pris:
        var += 1
    forme = f"[{t}_{n}.{var}]"
    return {"rep": forme, "att": v, "forme": forme}


def f_variante_point_perdu(j, v, ctx, rng):
    """`[NOM_1.2]` recopié `[NOM_12]` ou `[NOM_1,2]` (spec P2-399 § 5)."""
    t, n, k = decompose(j)
    if k is None:
        return None
    forme = rng.choice([f"[{t}_{n}{k}]", f"[{t}_{n},{k}]"])
    return {"rep": forme, "att": v, "forme": forme}


FAMILLES = {
    "recopie": f_recopie,
    "casse": f_casse,
    "espaces": f_espaces,
    "markdown": f_markdown,
    "crochets_perdus": f_crochets_perdus,
    "crochet_tronque": f_crochet_tronque,
    "separateur": f_separateur,
    "traduit": f_traduit,
    "zero_de_tete": f_zero_de_tete,
    "deplace": f_deplace,
    "duplique": f_duplique,
    "colle": f_colle,
    "invente": f_invente,
    "autre_dossier": f_autre_dossier,
    "variante_inventee": f_variante_inventee,
    "variante_point_perdu": f_variante_point_perdu,
}

# Familles qui ne visent qu'un jeton d'une forme particulière.
_CIBLES = {
    "variante_inventee": lambda j: decompose(j)[0] == "NOM"
    and decompose(j)[2] is None,
    "variante_point_perdu": lambda j: decompose(j)[2] is not None,
}


def construit(segments, table, cible, deformation):
    """(réponse, attendu) : segments recollés, le segment n° [cible]
    remplacé par la déformation. attendu None si la famille n'en a pas."""
    rep, att = [], []
    for i, seg in enumerate(segments):
        if "texte" in seg:
            texte = seg["texte"]
            if deformation.get("colle"):
                if i == cible - 1:
                    texte = texte.rstrip()
                elif i == cible + 1:
                    texte = texte.lstrip()
            rep.append(texte)
            att.append(texte)
        elif i == cible:
            rep.append(deformation["rep"])
            att.append(deformation["att"])
        else:
            rep.append(seg["jeton"])
            att.append(table[seg["jeton"]])
    rep.append(deformation.get("suffixe_rep", ""))
    att.append(deformation.get("suffixe_att", ""))
    reponse = "".join(rep)
    attendu = None if None in att else "".join(att)
    return reponse, attendu


def genere_cas(documents, graine=GRAINE):
    """Cas (dicts) pour chaque document masqué ayant au moins un jeton et
    chaque famille applicable. Déterministe pour une graine donnée."""
    rng = random.Random(graine)
    docs = [d for d in documents
            if any("jeton" in s for s in d["segments"])]
    cas = []
    for i, doc in enumerate(docs):
        voisin = docs[(i + 1) % len(docs)]
        ctx = {"table": doc["table"], "table_voisine": voisin["table"]}
        indices = [k for k, s in enumerate(doc["segments"]) if "jeton" in s]
        for famille, fonction in FAMILLES.items():
            filtre = _CIBLES.get(famille)
            candidats = [k for k in indices
                         if filtre is None
                         or filtre(doc["segments"][k]["jeton"])]
            if not candidats:
                continue
            cible = rng.choice(candidats)
            jeton = doc["segments"][cible]["jeton"]
            deformation = fonction(jeton, doc["table"][jeton], ctx, rng)
            if deformation is None:
                continue
            reponse, attendu = construit(doc["segments"], doc["table"],
                                         cible, deformation)
            cas.append({
                "id": f"{doc['id']}:{famille}",
                "source": doc.get("source"),
                "famille": famille,
                "forme": deformation["forme"],
                "reponse": reponse,
                "attendu": attendu,
                "table": doc["table"],
            })
    return cas


def fusionne(chemin_ref, chemin_noms, n_ref):
    """Documents d'entrée : les [n_ref] premiers du corpus de référence et
    tout le corpus « patronyme répété », identifiants préfixés."""
    docs = []
    with open(chemin_ref, encoding="utf-8") as f:
        for k, ligne in enumerate(f):
            if k >= n_ref:
                break
            d = json.loads(ligne)
            docs.append({"id": f"ref-{d['id']}", "source": "reference",
                         "text": d["text"]})
    with open(chemin_noms, encoding="utf-8") as f:
        for ligne in f:
            d = json.loads(ligne)
            docs.append({"id": f"pat-{d['id']}", "source": "patronyme_repete",
                         "text": d["text"]})
    return docs


def _ecrit(chemin, lignes):
    with open(chemin, "w", encoding="utf-8") as f:
        for ligne in lignes:
            f.write(json.dumps(ligne, ensure_ascii=False) + "\n")


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    sous = ap.add_subparsers(dest="mode", required=True)
    e = sous.add_parser("entree")
    e.add_argument("--reference", required=True)
    e.add_argument("--noms", required=True)
    e.add_argument("--n-reference", type=int, default=300)
    e.add_argument("--out", required=True)
    c = sous.add_parser("cas")
    c.add_argument("--masque", required=True)
    c.add_argument("--seed", type=int, default=GRAINE)
    c.add_argument("--out", required=True)
    a = ap.parse_args(argv)
    if a.mode == "entree":
        docs = fusionne(a.reference, a.noms, a.n_reference)
        _ecrit(a.out, docs)
        print(f"{len(docs)} documents d'entrée", file=sys.stderr)
    else:
        with open(a.masque, encoding="utf-8") as f:
            docs = [json.loads(ligne) for ligne in f if ligne.strip()]
        cas = genere_cas(docs, a.seed)
        _ecrit(a.out, cas)
        print(f"{len(cas)} cas", file=sys.stderr)


if __name__ == "__main__":
    main()
