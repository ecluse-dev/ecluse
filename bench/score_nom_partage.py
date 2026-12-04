#!/usr/bin/env python3
"""Scoreur de P2-370 (mesure ; rien n'est corrige) : restauration des noms
a jeton partage (limite 5.3 de LIMITES.md).

Entree : le corpus `generate_corpus_nom_partage.py` et la sortie de
`mesure_nom_partage.dart` (`Ecluse.redact` puis `Ecluse.restore` sur le texte
masque renvoye tel quel). Chemin mesure : `Ecluse.redact` + `Ecluse.restore`.
Aucune valeur de document n'est imprimee : formes, comptes et pourcentages.

Usage :
    python3 bench/score_nom_partage.py paires CORPUS SORTIE
    python3 bench/score_nom_partage.py generique CORPUS SORTIE [CORPUS SORTIE ...]
"""

import json
import re
import sys
from collections import Counter, defaultdict

JETON = re.compile(r"\[NOM_(\d+)\]")


def lire(chemin):
    with open(chemin, encoding="utf-8") as fh:
        return [json.loads(l) for l in fh if l.strip()]


def mots(s):
    return set(re.findall(r"[\wÀ-ÿ]+", s.lower()))


def decoupe(doc, restaure):
    """Les deux mentions restaurees, ou None si le texte autour a bouge."""
    t = doc["text"]
    m1, m2 = doc["mentions"]
    pre, mid, post = t[:m1["start"]], t[m1["end"]:m2["start"]], t[m2["end"]:]
    if not (restaure.startswith(pre) and restaure.endswith(post)):
        return None
    coeur = restaure[len(pre):len(restaure) - len(post)]
    i = coeur.find(mid)
    if i < 0:
        return None
    return coeur[:i], coeur[i + len(mid):]


def classe(doc, sortie):
    """Classe d'un document `paire`/`meme`.

    - `non_masque` : moins de deux jetons NOM dans le texte masque (une
      mention au moins reste en clair : autre defaut, compte a part) ;
    - `deux_jetons` : deux jetons differents (rien de partage) ;
    - `partage_exact` : un jeton partage et texte restaure identique ;
    - `partage_faux` : un jeton partage et texte restaure different.
    """
    jetons = JETON.findall(sortie["masque"])
    if len(jetons) < 2:
        return "non_masque"
    if len(set(jetons)) > 1:
        return "deux_jetons_exact" if sortie["restaure"] == doc["text"] else "deux_jetons_faux"
    return "partage_exact" if sortie["restaure"] == doc["text"] else "partage_faux"


def nature(doc, sortie):
    """Nature de l'ecart sur un document `partage_faux`."""
    m1, m2 = doc["mentions"]
    t = doc["text"]
    o1, o2 = t[m1["start"]:m1["end"]], t[m2["start"]:m2["end"]]
    d = decoupe(doc, sortie["restaure"])
    if d is None:
        return "hors_mentions", "?", set()
    r1, r2 = d
    # quelle mention est changee, et laquelle des deux formes survit
    changees = [i for i, (o, r) in enumerate(((o1, r1), (o2, r2))) if o != r]
    survivante = m1["forme"] if r1 == r2 and r1 == o1 else (
        m2["forme"] if r1 == r2 and r1 == o2 else "autre")
    effets = set()
    for o, r in ((o1, r1), (o2, r2)):
        if o == r:
            continue
        ajout, perte = mots(r) - mots(o), mots(o) - mots(r)
        if ajout:
            effets.add("ajoute_un_mot")
        if perte:
            effets.add("perd_un_mot")
        if not ajout and not perte:
            effets.add("meme_mots_autre_ecriture")
    return f"{len(changees)}_mention(s)", survivante, effets


def paires(corpus, sortie):
    docs = {d["id"]: d for d in lire(corpus)}
    sorties = {s["id"]: s for s in lire(sortie)}
    par_famille = defaultdict(Counter)
    par_paire = defaultdict(Counter)
    par_forme = defaultdict(Counter)
    par_ctx = defaultdict(Counter)
    effets_tot = Counter()
    survivantes = Counter()
    fuites = Counter()  # nom de famille laisse en clair dans le texte masque
    fuites_f2 = Counter()
    for id_, d in docs.items():
        s = sorties[id_]
        if d["famille"] == "deux":
            jetons = JETON.findall(s["masque"])
            c = ("deux_personnes_un_jeton" if len(set(jetons)) == 1 and len(jetons) >= 2
                 else "non_masque" if len(jetons) < 2
                 else "deux_jetons_exact" if s["restaure"] == d["text"] else "deux_jetons_faux")
            par_famille["deux"][c] += 1
            continue
        c = classe(d, s)
        par_famille[d["famille"]][c] += 1
        if d["famille"] == "meme" and any(n.lower() in s["masque"].lower() for n in d["noms"]):
            fuites["meme"] += 1
            fuites_f2[(d["mentions"][0]["forme"], d["mentions"][1]["forme"])] += 1
        if d["famille"] != "paire":
            continue
        f1, f2 = (m["forme"] for m in d["mentions"])
        if any(n.lower() in s["masque"].lower() for n in d["noms"]):
            fuites["paire"] += 1
            fuites_f2[(f1, f2)] += 1
        cle = tuple(sorted((f1, f2)))
        for table in (par_paire[cle], par_ctx[d["contexte"]]):
            table[c] += 1
        for f in (f1, f2):
            par_forme[f][c] += 1
        if c == "partage_faux":
            n, surv, effets = nature(d, s)
            effets_tot.update(effets)
            survivantes[surv] += 1

    def pct(a, b):
        return f"{100 * a / b:5.1f} %" if b else "  n/a"

    print("## Familles (écho : Ecluse.redact puis Ecluse.restore)")
    for fam in ("paire", "meme", "deux"):
        t = par_famille[fam]
        n = sum(t.values())
        print(f"- {fam} : {n} documents ; " + ", ".join(f"{k} {v}" for k, v in sorted(t.items())))
    t = par_famille["paire"]
    masques = sum(t.values()) - t["non_masque"]
    print(f"\nParmi les {masques} paires de formes dont les deux mentions sont masquées :")
    print(f"- jeton partagé : {pct(t['partage_exact'] + t['partage_faux'], masques)}")
    print(f"- texte restauré FAUX (jeton partagé) : {t['partage_faux']} / {masques} = {pct(t['partage_faux'], masques)}")
    print(f"- deux jetons : {pct(t['deux_jetons_exact'] + t['deux_jetons_faux'], masques)} (restauration fausse : {t['deux_jetons_faux']})")
    print(f"- mention restée en clair (autre défaut) : {t['non_masque']} / {sum(t.values())}")
    print("\n## Par contexte")
    for k, t in sorted(par_ctx.items()):
        m = sum(t.values()) - t["non_masque"]
        print(f"- {k} : faux {t['partage_faux']} / masqués {m} = {pct(t['partage_faux'], m)} ; non masqués {t['non_masque']}")
    print("\n## Par forme (documents où la forme figure, l'autre forme quelconque)")
    for f, t in sorted(par_forme.items()):
        m = sum(t.values()) - t["non_masque"]
        print(f"- {f:20s} faux {t['partage_faux']:3d} / masqués {m:3d} = {pct(t['partage_faux'], m)} ; non masqués {t['non_masque']}")
    print("\n## Par paire non ordonnée (faux / masqués ; « = » : jeton partagé et exact)")
    for cle, t in sorted(par_paire.items(), key=lambda kv: -kv[1]["partage_faux"] / max(1, sum(kv[1].values()) - kv[1]["non_masque"])):
        m = sum(t.values()) - t["non_masque"]
        print(f"- {cle[0]} + {cle[1]} : faux {t['partage_faux']}/{m} ; exact {t['partage_exact']} ; deux jetons {t['deux_jetons_exact'] + t['deux_jetons_faux']} ; non masqués {t['non_masque']}")
    print("\n## Nom de famille laissé en clair dans le texte masqué (autre défaut : fuite)")
    print(f"- paires de formes différentes : {fuites['paire']} / {sum(par_famille['paire'].values())} ; même forme deux fois : {fuites['meme']} / {sum(par_famille['meme'].values())}")
    for (a, b), v in sorted(fuites_f2.items(), key=lambda kv: -kv[1])[:12]:
        print(f"  - {a} puis {b} : {v}")
    print("\n## Nature de l'écart (documents partage_faux)")
    for k, v in effets_tot.most_common():
        print(f"- {k} : {v}")
    print("- forme qui survit aux deux endroits : " + ", ".join(f"{k} {v}" for k, v in survivantes.most_common()))


def generique(couples):
    print("## Corpus existants : écho redact -> restore (chemin Ecluse.redact + Ecluse.restore)")
    print("corpus | docs | docs avec nom | restauration inexacte | jeton NOM partagé par des écritures différentes | dont restauration inexacte")
    for corpus, sortie in couples:
        docs = lire(corpus)
        sorties = {s["id"]: s for s in lire(sortie)}
        avec_nom = inexact = partage = partage_inexact = indet = 0
        for d in docs:
            s = sorties[d["id"]]
            if not s["noms"]:
                continue
            avec_nom += 1
            ok = s["restaure"] == d["text"]
            inexact += not ok
            jetons = JETON.findall(s["masque"])
            if len(jetons) != len(s["noms"]):
                indet += 1
                continue
            surfaces = defaultdict(set)
            for j, (a, b) in zip(jetons, sorted(s["noms"])):
                surfaces[j].add(d["text"][a:b])
            if any(len(v) > 1 for v in surfaces.values()):
                partage += 1
                partage_inexact += not ok
        nom = corpus.rsplit("/", 1)[-1]
        print(f"{nom} | {len(docs)} | {avec_nom} | {inexact} | {partage} | {partage_inexact} (alignement jeton/entité impossible : {indet})")


if __name__ == "__main__":
    if len(sys.argv) >= 4 and sys.argv[1] == "paires":
        paires(sys.argv[2], sys.argv[3])
    elif len(sys.argv) >= 4 and sys.argv[1] == "generique" and len(sys.argv) % 2 == 0:
        generique(list(zip(sys.argv[2::2], sys.argv[3::2])))
    else:
        print(__doc__)
        sys.exit(64)
