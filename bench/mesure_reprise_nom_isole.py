#!/usr/bin/env python3
"""Mesure P2-584 : un nom masqué en tête de texte (« Mme Durand », liste de
trois noms) est-il masqué quand il est repris plus loin, isolé ?

Pourquoi. La sonde de #963 a noté qu'une deuxième mention d'un nom isolé
(« Anouar Benali a demandé… ») peut rester en clair après une liste masquée.
Cette mesure donne le taux de reprise en clair, par forme de tête et par
forme de reprise. Elle ne corrige rien (type `mesure`, `lib/` intact).

Témoins : tous fabriqués (prénoms et noms de listes fixes, aucune personne
visée), tirés avec une graine explicite. Trois formes de tête (civilité +
nom ; liste de trois « Prénom Nom » ; un « Prénom Nom ») ; deux variantes
(« même » : la reprise est un nom déjà masqué en tête ; « nouveau » : un
autre nom, jamais vu) ; deux formes de reprise (« Prénom Nom a demandé… » ;
« Nom a demandé… »). Un témoin sans tête (même phrase de reprise seule) dit
si la fuite tient à la tête ou à la phrase. 20 tirages par cellule.

Résultat par témoin : « masqué » (tous les mots du nom repris sont couverts),
« partiel » (certains), « en clair » (aucun). Le taux de reprise en clair
est donné avec son intervalle de Wilson à 95 %.

Chemin mesuré : `Ecluse.redact` sans option (`bench/run_spans.dart`, chemin
« defaut »), ce que reçoit le LLM. Pas le moteur seul.

Usage (racine du dépôt, après `melos bootstrap`) :
    bash bench/mesure_reprise_nom_isole.sh [graine]
"""

import argparse
import json
import random
import sys
from collections import defaultdict

import mesure_surmasquage_temoins as m

PRENOMS = ["Anouar", "Marie", "Jean", "Fatima", "Paul", "Élodie", "Karim",
           "Sophie", "Lucas", "Amina", "Hugo", "Léa", "Mehdi", "Camille",
           "Yanis", "Inès", "Thomas", "Nadia", "Antoine", "Laure", "Samir",
           "Chloé", "Julien", "Sarah", "Pierre"]
NOMS = ["Benali", "Ferrandou", "Durand", "Lefèvre", "Bernard", "Mansouri",
        "Girard", "Petit", "Moreau", "Haddad", "Roux", "Blanchard", "Garnier",
        "Perrin", "Chauvin", "Boukhari", "Lambert", "Fontaine", "Rey",
        "Marchand", "Colin", "Vidal", "Masson", "Brunet", "Daval"]
N_PAR_CELLULE = 20
TETES = ("civilite", "liste", "prenom_nom")
VARIANTES = ("meme", "nouveau")
REPRISES = ("prenom_nom", "nom_seul")
SUITE = "a demandé un rendez-vous mardi."


def tete(forme, personnes):
    """Texte de tête et noms qu'il masque (liste de (prénom, nom))."""
    (p1, n1), (p2, n2), (p3, n3) = personnes
    if forme == "civilite":
        return "Mme %s a été reçue lundi." % n1, [(p1, n1)]
    if forme == "liste":
        return ("%s %s, %s %s et %s %s ont été reçus lundi."
                % (p1, n1, p2, n2, p3, n3), personnes)
    return "%s %s est arrivé lundi." % (p1, n1), [(p1, n1)]


def temoins(seed):
    rng = random.Random(seed)
    sortie = []

    def tire_personnes(k):
        ps = rng.sample(PRENOMS, k)
        ns = rng.sample(NOMS, k)
        return list(zip(ps, ns))

    def ajoute(groupe, forme_tete, variante, reprise, texte_tete, cible):
        if reprise == "prenom_nom":
            nom = "%s %s" % cible
        else:
            nom = cible[1]
        debut = (texte_tete + " ") if texte_tete else ""
        d = len(debut)
        texte = debut + nom + " " + SUITE
        sortie.append({
            "id": "t-%05d" % len(sortie), "groupe": groupe,
            "tete": forme_tete, "variante": variante, "reprise": reprise,
            "text": texte, "vise": [d, d + len(nom)]})

    for forme_tete in TETES:
        for variante in VARIANTES:
            for reprise in REPRISES:
                for _ in range(N_PAR_CELLULE):
                    personnes = tire_personnes(4)
                    texte_tete, masques = tete(forme_tete, personnes[:3])
                    cible = (rng.choice(masques) if variante == "meme"
                             else personnes[3])
                    ajoute("avec_tete", forme_tete, variante, reprise,
                           texte_tete, cible)
    for reprise in REPRISES:
        for _ in range(N_PAR_CELLULE):
            ajoute("sans_tete", "aucune", "nouveau", reprise, "",
                   tire_personnes(1)[0])
    return sortie


def etat(t, spans):
    """« masque », « partiel » ou « clair » pour le nom repris du témoin."""
    sp = [(e[1], e[2]) for e in spans[t["id"]]["defaut"]]
    d, f = t["vise"]
    mots = [w for w in m.mots_du_texte(t["text"]) if w[0] >= d and w[1] <= f]
    couverts = [m.recouvre(w, sp) for w in mots]
    if mots and all(couverts):
        return "masque"
    return "partiel" if any(couverts) else "clair"


def agrege(corpus, spans):
    agg = defaultdict(lambda: defaultdict(int))
    for t in corpus:
        e = etat(t, spans)
        for cle in ((t["groupe"], t["tete"], t["variante"], t["reprise"]),
                    (t["groupe"], t["tete"], t["variante"], "toutes"),
                    (t["groupe"], "toutes", t["variante"], "toutes")):
            a = agg[cle]
            a["n"] += 1
            a[e] += 1
    return agg


def cellule(a):
    lo, hi = m.wilson(a["clair"], a["n"])
    return "%d/%d = %.1f %% (%.1f à %.1f) ; partiel %d" % (
        a["clair"], a["n"], 100 * a["clair"] / a["n"] if a["n"] else 0.0,
        lo, hi, a["partiel"])


def tableau(corpus, spans):
    agg = agrege(corpus, spans)
    out = ["| Groupe | Tête | Variante | Reprise | En clair (Wilson 95 %) ; "
           "partiel |", "|---|---|---|---|---|"]
    for cle in sorted(agg):
        out.append("| %s | %s | %s | %s | %s |" % (*cle, cellule(agg[cle])))
    return "\n".join(out)


def effectifs(corpus):
    n = defaultdict(int)
    for t in corpus:
        n[(t["groupe"], t["tete"], t["variante"], t["reprise"])] += 1
    return n


def cmd_generer(args):
    corpus = temoins(args.seed)
    with open(args.out, "w", encoding="utf-8") as f:
        for t in corpus:
            f.write(json.dumps(t, ensure_ascii=False) + "\n")
    print("%d témoins écrits dans %s (graine %d)" % (
        len(corpus), args.out, args.seed))


def cmd_score(args):
    corpus = [json.loads(x) for x in open(args.corpus, encoding="utf-8")
              if x.strip()]
    spans = m.charge_spans(args.spans)
    if [t for t in corpus if t["id"] not in spans]:
        print("ÉCHEC : témoins sans résultat", file=sys.stderr)
        return 1
    n = effectifs(corpus)
    print("Effectif minimal par cellule : %d témoins (%d au total)\n"
          % (min(n.values()), len(corpus)))
    print("### Chemin `Ecluse.redact` sans option : reprise en clair du "
          "nom isolé\n")
    print(tableau(corpus, spans))
    return 0


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    sp = ap.add_subparsers(dest="cmd", required=True)
    g = sp.add_parser("generer")
    g.add_argument("--seed", type=int, required=True)
    g.add_argument("--out", required=True)
    s = sp.add_parser("score")
    s.add_argument("corpus")
    s.add_argument("spans")
    a = ap.parse_args()
    return {"generer": cmd_generer, "score": cmd_score}[a.cmd](a) or 0


if __name__ == "__main__":
    sys.exit(main())
