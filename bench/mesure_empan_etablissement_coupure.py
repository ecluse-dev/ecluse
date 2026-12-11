#!/usr/bin/env python3
"""Mesure P2-549 : où couper l'empan `etablissement` ?

Pourquoi. P2-540 a montré que l'empan `etablissement` absorbe des mots du récit
derrière un type ou un sigle (« Retour au foyer après la sortie »). Couper plus
court épargnerait ce récit, mais un nom d'établissement de plusieurs mots
(« Les Jardins de Marbrune ») resterait alors en partie en clair. Ce script
chiffre les deux côtés de l'arbitrage, sans rien corriger.

Corpus. Les 12 gabarits de récit de P2-540 (importés, pas recopiés), les 9
types et les 12 sigles de P2-540, avec un NOM D'ÉTABLISSEMENT SYNTHÉTIQUE de 1
à 4 mots inséré juste après le type ou le sigle (« foyer Les Tilleuls »). Les
noms sont inventés ; aucun nom d'établissement réel, aucune donnée personnelle.
Chaque phrase est construite avec ses positions : type, nom, récit sont connus.
Pour chaque couple (type ou sigle, gabarit), une phrase sans nom (côté récit :
reprend P2-540) et une phrase pour chaque longueur de nom de 1 à 4 mots.

Mesure. Chemin `Ecluse.redact` sans option (`bench/run_spans.dart`, chemin
« defaut ») : c'est ce que reçoit le LLM. Pour chaque phrase on recompose les
empans comme si l'empan `etablissement` qui touche le type s'arrêtait N mots
après le type ou le sigle (N = 0 à 4 ; N = 0 : le type seul ; « main » :
l'empan tel que rendu). Les autres empans (autres types) restent tels quels.
 - caractères de nom en clair : caractères alphanumériques du nom sous aucun
   empan ;
 - mots du récit épargnés : mots du récit (hors type, hors nom) recouverts par
   l'empan réel `etablissement`, qui ne le sont plus après la coupure.
Un mot du récit déjà non masqué sur main n'est pas compté comme épargné.
Le « tous » du tableau n'existe plus : mêler phrases avec et sans nom
n'aurait pas de sens (le récit absorbé n'apparaît que sans nom).

Usage (racine du dépôt, après `melos bootstrap`) :
    bash bench/mesure_empan_etablissement_coupure.sh [graine]
"""

import argparse
import json
import random
import sys
from collections import defaultdict

import mesure_empan_etablissement_recit as r
import mesure_surmasquage_temoins as m

# Noms d'établissement synthétiques, par nombre de mots (1 à 4). Inventés.
NOMS = {
    1: ["Brindille", "Aurelys", "Saint-Almoran", "Valombre", "Ternaline"],
    2: ["Les Tilleuls", "Les Roselières", "Val Doré", "Les Hirondelles",
        "Clos Margaux"],
    3: ["Val des Ormes", "Les Jardins Clairs", "Clos du Mérisier",
        "Le Pré Fleuri", "La Source Claire"],
    4: ["Les Jardins de Marbrune", "Les Hauts de Valmer",
        "Le Clos des Aulnes", "La Maison des Glycines",
        "Les Terrasses du Lac"],
}
COUPURES = [0, 1, 2, 3, 4]  # mots gardés après le type ; None = main


def temoins(seed):
    """Un témoin par (gabarit, type ou sigle, longueur de nom), nom tiré."""
    rng = random.Random(seed)
    sortie = []
    for categorie, liste in (("type", r.TYPES),
                             ("sigle", [(s, "m") for s in r.SIGLES])):
        for mot, genre in liste:
            art = r.articles(genre)
            for g in r.GABARITS:
                # k = 0 : phrase de P2-540, sans nom (côté « récit »).
                for k in (0, 1, 2, 3, 4):
                    nom = rng.choice(NOMS[k]) if k else ""
                    groupe = (mot + " " + nom) if k else mot
                    # Le gabarit reçoit « type nom » à la place de {T}.
                    texte = g.format(T=groupe, **art)
                    i = texte.index(groupe)
                    d_nom = i + len(mot) + (1 if k else 0)
                    sortie.append({
                        "id": f"{categorie}-{len(sortie):05d}",
                        "categorie": categorie, "mot": mot, "gabarit": g,
                        "k": k, "text": texte,
                        "type": [i, i + len(mot)],
                        "nom": [d_nom, d_nom + len(nom)]})
    return sortie


def coupe(texte, spans, type_pos, n):
    """Empans après coupure : tout empan `etablissement` qui touche le mot du
    type est raccourci à `n` mots après lui ; les autres sont inchangés.
    n None : aucun changement (main)."""
    if n is None:
        return list(spans)
    mots = m.mots_du_texte(texte)
    apres = [w for w in mots if w[0] >= type_pos[1]]
    # Moins de n mots après le type : la phrase finit avant, rien à couper.
    fin = type_pos[1] if n == 0 else (
        apres[n - 1][1] if len(apres) >= n else len(texte))
    res = []
    for typ, a, b in spans:
        if typ == "etablissement" and a < type_pos[1] and type_pos[0] < b:
            res.append((typ, a, min(b, fin)))
        else:
            res.append((typ, a, b))
    return res


def caracteres_en_clair(texte, nom_pos, spans):
    """(caractères alphanumériques du nom, dont en clair)."""
    tot = clair = 0
    for i in range(nom_pos[0], nom_pos[1]):
        if texte[i].isalnum():
            tot += 1
            if not any(a <= i < b for _, a, b in spans):
                clair += 1
    return tot, clair


def mots_recit(texte, type_pos, nom_pos):
    return [w for w in m.mots_du_texte(texte)
            if not (type_pos[0] <= w[0] and w[1] <= type_pos[1])
            and not (nom_pos[0] <= w[0] and w[1] <= nom_pos[1])]


def evalue(t, spans):
    """{coupure: (car_nom, car_clair, nom_entier, epargnes)} et le nombre de
    mots du récit absorbés par l'empan réel."""
    texte, tp, np_ = t["text"], t["type"], t["nom"]
    reels = [tuple(s) for s in spans]
    etab_reel = [(a, b) for typ, a, b in reels if typ == "etablissement"]
    recit = mots_recit(texte, tp, np_)
    autres = [(a, b) for typ, a, b in reels if typ != "etablissement"]
    absorbes = [w for w in recit if m.recouvre(w, etab_reel)
                and not m.recouvre(w, autres)]
    res = {}
    for n in COUPURES + [None]:
        sp = coupe(texte, reels, tp, n)
        tot, clair = caracteres_en_clair(texte, np_, sp)
        etab = [(a, b) for typ, a, b in sp if typ == "etablissement"]
        epargnes = [w for w in absorbes if not m.recouvre(w, etab)]
        res[n] = (tot, clair, clair == 0, len(epargnes))
    return res, len(absorbes)


def agrege(corpus, spans):
    """par[(cle_groupe, coupure)] = [phrases, car, clair, entiers, epargnes,
    absorbes]. Groupes : ('k', k), ('gabarit', g), ('tous', '*')."""
    par = defaultdict(lambda: [0, 0, 0, 0, 0, 0])
    for t in corpus:
        res, absorbes = evalue(t, spans[t["id"]]["defaut"])
        cote = "gabarit_avec" if t["k"] else "gabarit_sans"
        for groupe in (("k", t["k"]), (cote, t["gabarit"]),
                       ("tous", "*")):
            for n, (tot, clair, entier, ep) in res.items():
                a = par[(groupe, n)]
                a[0] += 1
                a[1] += tot
                a[2] += clair
                a[3] += 1 if entier else 0
                a[4] += ep
                a[5] += absorbes
    return par


def etiquette(n):
    return "main" if n is None else "type + %d mot%s" % (
        n, "s" if n > 1 else "")


def tableau_par_k(par):
    out = ["| Longueur du nom | Coupure | phrases | noms entièrement masqués "
           "| caractères de nom en clair | mots du récit épargnés "
           "(sur absorbés) |", "|---|---|---:|---:|---|---|"]
    for k in (0, 1, 2, 3, 4):
        groupe = ("k", k)
        for n in COUPURES + [None]:
            a = par[(groupe, n)]
            if not a[0]:
                continue
            nom = "sans nom" if k == 0 else "%d mot%s" % (
                k, "s" if k > 1 else "")
            if k == 0:  # pas de nom : seules les colonnes du récit comptent
                masque = clair = "—"
            else:
                masque = "%d (%.1f %%)" % (a[3], 100 * a[3] / a[0])
                clair = "%d / %d (%.1f %%)" % (
                    a[2], a[1], 100 * a[2] / a[1] if a[1] else 0.0)
            out.append("| %s | %s | %d | %s | %s | %d / %d (%.1f %%) |" % (
                nom, etiquette(n), a[0], masque, clair, a[4], a[5],
                100 * a[4] / a[5] if a[5] else 0.0))
    return "\n".join(out)


def tableau_par_gabarit(par, corpus):
    gabarits = []
    for t in corpus:
        if t["gabarit"] not in gabarits:
            gabarits.append(t["gabarit"])
    out = ["| Gabarit | sans nom : phrases | mots du récit absorbés (main) "
           "| épargnés N=1 / 2 / 3 / 4 | avec nom : phrases "
           "| caractères de nom en clair N=1 / 2 / 3 / 4 / main |",
           "|---|---:|---:|---|---:|---|"]
    for g in gabarits:
        sans = par[(("gabarit_sans", g), None)]
        avec = par[(("gabarit_avec", g), None)]
        ep = " / ".join(str(par[(("gabarit_sans", g), n)][4])
                        for n in (1, 2, 3, 4))
        cl = " / ".join("%.1f %%" % (
            100 * par[(("gabarit_avec", g), n)][2]
            / par[(("gabarit_avec", g), n)][1])
            for n in (1, 2, 3, 4, None))
        out.append("| %s | %d | %d | %s | %d | %s |" % (
            g, sans[0], sans[5], ep, avec[0], cl))
    return "\n".join(out)


def mots_couverts(corpus, spans):
    """Types et sigles dont l'empan réel (main) laisse moins de 10 % du nom en
    clair : seuls ceux-là peuvent dire ce que coûte une coupure plus courte ;
    pour les autres (« hôpital Les Tilleuls »), le nom fuit déjà sur main."""
    cumul = defaultdict(lambda: [0, 0])
    for t in corpus:
        if not t["k"]:
            continue
        res, _ = evalue(t, spans[t["id"]]["defaut"])
        tot, clair, _, _ = res[None]
        cumul[t["mot"]][0] += tot
        cumul[t["mot"]][1] += clair
    return {mot for mot, (tot, clair) in cumul.items()
            if tot and clair / tot < 0.10}


def cmd_generer(args):
    corpus = temoins(args.seed)
    with open(args.out, "w", encoding="utf-8") as f:
        for t in corpus:
            f.write(json.dumps(t, ensure_ascii=False) + "\n")
    print(f"{len(corpus)} témoins écrits dans {args.out} (graine {args.seed})")


def cmd_score(args):
    corpus = [json.loads(x) for x in open(args.corpus, encoding="utf-8")
              if x.strip()]
    spans = m.charge_spans(args.spans)
    if [t for t in corpus if t["id"] not in spans]:
        print("ÉCHEC : témoins sans résultat", file=sys.stderr)
        return 1
    par = agrege(corpus, spans)
    couverts = mots_couverts(corpus, spans)
    print("### Chemin `Ecluse.redact` sans option, coupure simulée de "
          "l'empan `etablissement`\n")
    print(tableau_par_k(par))
    print("\n### Seulement les types et sigles dont l'empan réel couvre le "
          "nom (fuite de `main` sous 10 %% sur ce mot) : %s\n" % ", ".join(
              sorted(couverts)))
    sous = [t for t in corpus if t["mot"] in couverts]
    print(tableau_par_k(agrege(sous, spans)))
    print("\n### Par gabarit de récit (tous types et sigles)\n")
    print(tableau_par_gabarit(par, corpus))
    return 0


def main():
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    sp = p.add_subparsers(dest="cmd", required=True)
    g = sp.add_parser("generer")
    g.add_argument("--seed", type=int, required=True)
    g.add_argument("--out", required=True)
    s = sp.add_parser("score")
    s.add_argument("corpus")
    s.add_argument("spans")
    a = p.parse_args()
    return {"generer": cmd_generer, "score": cmd_score}[a.cmd](a) or 0


if __name__ == "__main__":
    sys.exit(main())
