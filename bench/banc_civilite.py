#!/usr/bin/env python3
"""Banc du suffixe de civilite (P2-353, spec P2-348 § 5.2), SANS toucher au moteur.

Le moteur ne produit pas de jeton a suffixe (`[NOM_1b]`) : ce banc **simule** le
schema recommande par la spec (option (c)) et le mesure. Ce n'est donc PAS une
mesure de `Ecluse.redact` : c'est celle d'un prototype ecrit ici (masquage par
suffixe, restauration en deux temps), pour savoir, avant tout code, combien
survit aux transformations deterministes d'une reponse. Le chiffre
« aujourd'hui » du moteur reel vient du banc `run_redact_bench.dart`
(restaurations non identiques sur le meme `text`) ; ce banc en donne l'equivalent
simule, pour verifier que la simulation reproduit le defaut.

Prototype (spec § 3.1 et § 3.2) :
- par identite, la **forme de reference** est la mention la plus longue (la
  plus complete ; a egalite, la premiere) ; son jeton est `[NOM_k]` ;
- toute autre forme recoit un suffixe : `b`, `c`… par rang d'apparition de la
  forme dans le dossier (jamais selon la civilite) ;
- restauration : jeton exact (`[NOM_kb]`) d'abord, puis repli sur la base
  (`[NOM_k]`) si le suffixe a ete perdu ; un suffixe inconnu du dossier n'est
  jamais restaure en silence (jeton non resolu, regle 4).

Trois ecritures du suffixe, comparees (spec § 3.1) : A `[NOM_1b]`,
B `[NOM_1_b]`, C `[NOM_1~b]`.

Neuf transformations deterministes de la sortie masquee (spec § 5.2) : copie,
minuscules, ponctuation collee, echappement markdown, crochets supprimes,
doublement d'espace, gras, suffixe supprime, permutation de deux suffixes.

Mesure par mention (la transformation conserve le nombre et l'ordre des
jetons) :
- **exacte** : la valeur restauree est la forme d'origine ;
- **repli** : le suffixe manquait, la base a ete restauree, et ce n'est pas la
  forme d'origine (le defaut d'aujourd'hui, jamais pire) ;
  Un jeton de base qui restaure une forme autre que celle d'origine est un
  repli meme quand un echange l'a place la : il est indiscernable d'un suffixe
  perdu ;
- **non resolue** : jeton absent de la carte ou jeton perdu (laisse tel quel) ;
- **fausse silencieuse** : un suffixe present a ete resolu vers une AUTRE forme
  que l'origine, ou vers une autre personne : la seule erreur grave.

N'imprime que des comptes, jamais un texte de document.

Usage :
    python3 banc_civilite.py --corpus civilite/corpus_civilite.jsonl
"""

import argparse
import collections
import json
import re

ECRITURES = {
    "A": ("[NOM_{k}{s}]", ""),
    "B": ("[NOM_{k}_{s}]", "_"),
    "C": ("[NOM_{k}~{s}]", "~"),
}
LETTRES = "bcdefghij"


def jeton(ecriture, k, rang):
    """Jeton de l'identite k ; rang 0 = base (pas de suffixe)."""
    if rang == 0:
        return f"[NOM_{k}]"
    modele = ECRITURES[ecriture][0]
    return modele.format(k=k, s=LETTRES[rang - 1])


def motif_jeton(ecriture):
    sep = ECRITURES[ecriture][1]
    sep = re.escape(sep)
    # Crochets facultatifs et echappables (transformations) ; suffixe colle,
    # jamais separe par une espace, et non suivi d'une lettre.
    return re.compile(
        r"(?P<ouv>\\?\[)?NOM_(?P<k>\d+)(?:" + sep + r"(?P<s>[a-z])(?![a-z]))?"
        r"(?P<fer>\\?\])?", re.IGNORECASE)


def masque(doc, ecriture):
    """Texte masque, carte {jeton: forme restauree}, jetons dans l'ordre.

    `carte[k]` : {rang: forme} par identite ; la forme de rang 0 est la
    reference.
    """
    par_personne = collections.defaultdict(list)
    for m in doc["mentions"]:
        par_personne[m["personne"]].append(m)
    carte, rangs = {}, {}
    for p, ments in par_personne.items():
        k = p + 1
        formes = [m["forme"] for m in ments]
        reference = max(formes, key=lambda f: (len(f), -formes.index(f)))
        ordre = [reference]
        for f in formes:
            if f not in ordre:
                ordre.append(f)
        carte[k] = dict(enumerate(ordre))
        rangs[k] = {f: r for r, f in enumerate(ordre)}
    texte, dernier, jetons = "", 0, []
    for m in doc["mentions"]:
        k = m["personne"] + 1
        t = jeton(ecriture, k, rangs[k][m["forme"]])
        texte += doc["text"][dernier:m["start"]] + t
        dernier = m["end"]
        jetons.append(t)
    texte += doc["text"][dernier:]
    return texte, carte, jetons


def restaure(texte, carte, ecriture):
    """Resolutions, dans l'ordre : (k, rang ou None, valeur ou None, via_repli)."""
    motif = motif_jeton(ecriture)
    res = []
    for m in motif.finditer(texte):
        k = int(m.group("k"))
        s = m.group("s")
        formes = carte.get(k)
        if formes is None:
            res.append((k, None, None, False))
            continue
        if s is None:
            res.append((k, 0, formes[0], True))  # base, ou repli
            continue
        rang = LETTRES.find(s.lower()) + 1
        if rang <= 0 or rang not in formes:
            res.append((k, None, None, False))  # suffixe inconnu : refus
            continue
        res.append((k, rang, formes[rang], False))
    return res


# --- transformations -------------------------------------------------------

def sur_jetons(texte, ecriture, f):
    motif = motif_jeton(ecriture)
    sortie, dernier, i = [], 0, 0
    for m in motif.finditer(texte):
        sortie.append(texte[dernier:m.start()])
        sortie.append(f(m, i))
        dernier = m.end()
        i += 1
    sortie.append(texte[dernier:])
    return "".join(sortie)


def t_copie(t, e):
    return t


def t_minuscules(t, e):
    return t.lower()


def t_ponctuation(t, e):
    return sur_jetons(
        t, e, lambda m, i: f"«{m.group(0)}»" if i % 2 else f"{m.group(0)},")


def t_echappement(t, e):
    return sur_jetons(
        t, e, lambda m, i: m.group(0).replace("[", "\\[").replace("]", "\\]"))


def t_sans_crochets(t, e):
    return sur_jetons(t, e, lambda m, i: m.group(0).strip("[]"))


def t_double_espace(t, e):
    return t.replace(" ", "  ")


def t_gras(t, e):
    return sur_jetons(t, e, lambda m, i: f"**{m.group(0)}**")


def t_sans_suffixe(t, e):
    return sur_jetons(t, e, lambda m, i: f"[NOM_{m.group('k')}]")


def t_permutation(t, e):
    """Le LLM echange deux ecritures d'une meme identite : pour chaque
    identite a plusieurs jetons distincts, les deux premiers sont permutes."""
    vus = collections.defaultdict(list)
    for m in motif_jeton(e).finditer(t):
        k = m.group("k")
        if m.group(0) not in vus[k]:
            vus[k].append(m.group(0))
    echange = {}
    for k, formes in vus.items():
        if len(formes) >= 2:
            echange[formes[0]], echange[formes[1]] = formes[1], formes[0]
    return sur_jetons(t, e, lambda m, i: echange.get(m.group(0), m.group(0)))


TRANSFORMATIONS = [
    ("copie", t_copie), ("minuscules", t_minuscules),
    ("ponctuation", t_ponctuation), ("echappement", t_echappement),
    ("sans_crochets", t_sans_crochets), ("double_espace", t_double_espace),
    ("gras", t_gras), ("sans_suffixe", t_sans_suffixe),
    ("permutation", t_permutation),
]


# --- mesure ----------------------------------------------------------------

def juge_doc(doc, ecriture, transformation):
    """Rend un Counter de mentions par issue, et l'ensemble des issues du doc."""
    texte, carte, jetons = masque(doc, ecriture)
    sortie = transformation(texte, ecriture)
    res = restaure(sortie, carte, ecriture)
    issues = collections.Counter()
    if len(res) != len(doc["mentions"]):
        # La transformation a casse le comptage : chaque jeton perdu est non
        # resolu, jamais invente.
        issues["non_resolue"] += len(doc["mentions"]) - min(
            len(res), len(doc["mentions"]))
    for m, r in zip(doc["mentions"], res):
        k, rang, valeur, repli = r
        if valeur is None:
            issues["non_resolue"] += 1
        elif k != m["personne"] + 1:
            issues["fausse_silencieuse"] += 1
        elif valeur == m["forme"]:
            issues["exacte"] += 1
        elif repli:
            issues["repli"] += 1
        else:
            issues["fausse_silencieuse"] += 1
    return issues


def aujourdhui(doc):
    """Defaut d'aujourd'hui, simule : chaque identite est restauree avec sa
    forme de reference. Rend le nombre de mentions non identiques."""
    par = collections.defaultdict(list)
    for m in doc["mentions"]:
        par[m["personne"]].append(m["forme"])
    faux = 0
    for formes in par.values():
        ref = max(formes, key=lambda f: (len(f), -formes.index(f)))
        faux += sum(f != ref for f in formes)
    return faux


def lit(chemin):
    with open(chemin, encoding="utf-8") as f:
        return [json.loads(ligne) for ligne in f if ligne.strip()]


def mesure(docs):
    """{(ecriture, transformation): {total, par issue, dossiers...}}."""
    stats = {}
    for e in ECRITURES:
        for nom, t in TRANSFORMATIONS:
            c = collections.Counter()
            for d in docs:
                issues = juge_doc(d, e, t)
                c["mentions"] += sum(issues.values())
                for i, n in issues.items():
                    c[i] += n
                c["dossiers"] += 1
                c["dossiers_exacts"] += set(issues) <= {"exacte"}
                c["dossiers_fausse"] += "fausse_silencieuse" in issues
                c["dossiers_non_resolue"] += "non_resolue" in issues
            stats[(e, nom)] = c
    return stats


def main():
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("--corpus", required=True)
    a = p.parse_args()
    docs = lit(a.corpus)
    nm = sum(len(d["mentions"]) for d in docs)
    sans = sum(aujourdhui(d) > 0 for d in docs)
    fam = collections.Counter(d["kind"] for d in docs)
    print(f"civilité : {len(docs)} dossiers ({fam['variantes']} variantes, "
          f"{fam['couple']} couples, {fam['temoin']} témoins), {nm} mentions ; "
          f"simulation sans suffixe (aujourd'hui) : {sans} / {len(docs)} "
          f"dossiers restaurés de façon non identique")
    for kind in ("variantes", "couple", "temoin"):
        sous = [d for d in docs if d["kind"] == kind]
        print(f"  famille={kind} sans suffixe : "
              f"{sum(aujourdhui(d) > 0 for d in sous)} / {len(sous)} dossiers")
    stats = mesure(docs)
    for (e, nom), c in stats.items():
        print(f"  ecriture={e} transformation={nom} : mentions exactes "
              f"{c['exacte']} / {c['mentions']}, repli {c['repli']}, non "
              f"résolues {c['non_resolue']}, fausses silencieuses "
              f"{c['fausse_silencieuse']} ; dossiers exacts "
              f"{c['dossiers_exacts']} / {c['dossiers']}, à civilité fausse "
              f"silencieuse {c['dossiers_fausse']}")
    for kind in ("variantes", "couple", "temoin"):
        sous = [d for d in docs if d["kind"] == kind]
        for e in ECRITURES:
            c = mesure_une(sous, e, "copie")
            print(f"  famille={kind} ecriture={e} transformation=copie : "
                  f"dossiers exacts {c['dossiers_exacts']} / "
                  f"{c['dossiers']}, fausses silencieuses "
                  f"{c['fausse_silencieuse']}")


def mesure_une(docs, ecriture, nom):
    t = dict(TRANSFORMATIONS)[nom]
    c = collections.Counter()
    for d in docs:
        issues = juge_doc(d, ecriture, t)
        for i, n in issues.items():
            c[i] += n
        c["dossiers"] += 1
        c["dossiers_exacts"] += set(issues) <= {"exacte"}
    return c


if __name__ == "__main__":
    main()
