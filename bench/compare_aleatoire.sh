#!/usr/bin/env bash
# Comparaison sur phrases composées au hasard (P2-924) : dit si la révision
# APRES laisse en clair un caractère que la révision AVANT masquait.
#
#   bash bench/compare_aleatoire.sh [options] <révision avant> <révision après>
#   bash bench/compare_aleatoire.sh [options] --predictions <corpus> <avant> <après>
#
# Options : --n NOMBRE (25000), --graine GRAINE (253), --cas FICHIER (les vingt
# premiers cas avec leur phrase synthétique). `--predictions` compare des
# fichiers déjà produits (c'est ce que testent les tests unitaires).
#
# `--dossiers` (P2-965) : NOMBRE dossiers de deux pièces au lieu de phrases
# seules ; un nom de la pièce 1 est repris seul dans la pièce 2, et les deux
# passent par le même `Dossier`. Chaque pièce se compare à part. Rejouer les
# deux modes : aucun des deux ne contient l'autre.
#
# Complète `garde_couverture.sh`, qui ne voit que les formes de ses corpus.
# Ne compte PAS les masquages à tort : « plus masqué » peut être un gain ou un
# excès, à lire dans les cas.
#
# Sortie : des comptes, des numéros de phrase, la composition des cas (types de
# morceaux et séparateurs) et des positions. Jamais un texte : les phrases ne
# vont que dans le fichier de `--cas`.
# Code de sortie : 0 rien de démasqué, aucune restauration fausse ni erreur
# nouvelle ; 1 sinon ; 2 si la comparaison n'a pas pu se faire (règle 4).
set -uo pipefail

ICI=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
RACINE_DEPOT=$(cd "$ICI/.." && pwd)
export PATH="$PATH:/opt/dart-sdk/bin:$HOME/.pub-cache/bin"

echec() { echo "ÉCHEC : $*"; exit 2; }
usage() {
  echo "usage : compare_aleatoire.sh [--dossiers] [--n N] [--graine G] [--cas FICHIER] <avant> <après>"
  echo "        compare_aleatoire.sh [--cas FICHIER] --predictions <corpus> <avant> <après>"
  exit 2
}

N=25000
GRAINE=253
CAS=""
PREDICTIONS=""
GENERE=genere
while [ $# -gt 0 ]; do
  case "$1" in
    --n) [ $# -ge 2 ] || usage; N=$2; shift 2 ;;
    --graine) [ $# -ge 2 ] || usage; GRAINE=$2; shift 2 ;;
    --cas) [ $# -ge 2 ] || usage; CAS=$2; shift 2 ;;
    --predictions) PREDICTIONS=1; shift ;;
    --dossiers) GENERE=genere-dossiers; shift ;;
    --*) usage ;;
    *) break ;;
  esac
done

# comparer CORPUS AVANT APRES : rend 0, 1 ou 2.
comparer() {
  python3 -I - "$1" "$2" "$3" "$CAS" <<'PY'
import json, sys

corpus_f, avant_f, apres_f, cas_f = sys.argv[1:5]

def echec(motif):
    print(f"ÉCHEC : {motif}")
    sys.exit(2)

def lit(chemin, nom):
    # Découpage sur "\n" seul : un texte peut porter U+2028 ou U+0085.
    try:
        with open(chemin, encoding="utf-8", newline="") as f:
            docs = [json.loads(l) for l in f.read().split("\n") if l.strip()]
        return {d["id"]: d for d in docs}
    except (OSError, ValueError, KeyError):
        echec(f"{nom} illisible")

corpus, avant, apres = (lit(corpus_f, "corpus"), lit(avant_f, "avant"),
                        lit(apres_f, "après"))
if not corpus:
    echec("corpus vide")
for nom, preds in (("avant", avant), ("après", apres)):
    if set(preds) != set(corpus):
        echec(f"prédictions {nom} incomplètes "
              f"({len(set(corpus) - set(preds))} phrases sans prédiction)")

def couverts(texte, pred):
    # Positions en unités UTF-16 côté Dart ; les morceaux n'ont aucun
    # caractère hors du plan de base, elles valent donc celles de Python.
    return {i for e in pred["entities"]
            for i in range(e["start"], e["end"])
            if 0 <= i < len(texte) and not texte[i].isspace()}

demasques, plus, fausses, fausses_avant, erreurs, erreurs_avant = [], [], [], 0, [], 0
for i in sorted(corpus):
    texte, a, b = corpus[i]["text"], avant[i], apres[i]
    fausses_avant += bool(a.get("restauration_fausse"))
    erreurs_avant += "erreur" in a
    if b.get("restauration_fausse"):
        fausses.append((i, []))
    if "erreur" in b:
        # Une erreur n'envoie rien : ce n'est pas un caractère démasqué.
        if "erreur" not in a:
            erreurs.append((i, []))
        continue
    if "erreur" in a:
        continue
    ca, cb = couverts(texte, a), couverts(texte, b)
    if ca - cb:
        demasques.append((i, sorted(ca - cb)))
    elif cb - ca:
        plus.append((i, sorted(cb - ca)))

dossiers = {d["dossier"] for d in corpus.values() if "dossier" in d}
if dossiers:
    print(f"dossiers : {len(dossiers)}")
print(f"{'pièces' if dossiers else 'phrases'} : {len(corpus)}")
print(f"avec un caractère démasqué : {len(demasques)}")
print(f"avec plus de masquage : {len(plus)}")
print(f"restaurations fausses : {len(fausses)} (avant : {fausses_avant})")
print(f"erreurs nouvelles : {len(erreurs)} (erreurs avant : {erreurs_avant})")

def positions(p):
    return ",".join(map(str, p)) or "-"

graves = ([("démasqué", c) for c in demasques]
          + [("restauration fausse", c) for c in fausses]
          + [("erreur", c) for c in erreurs])
# Vingt cas : les graves d'abord, complétés par les « plus masqué ».
montres = (graves + [("plus masqué", c) for c in plus])[:20]
# Dans un dossier, une pièce ne se rejoue qu'après les précédentes.
def precedentes(i):
    d = corpus[i].get("dossier")
    return [] if d is None else [j for j in sorted(corpus)
                                 if j < i and corpus[j].get("dossier") == d]

for genre, (i, p) in montres:
    d = corpus[i].get("dossier")
    ou = "" if d is None else (
        f" (dossier {d}, pièce {len(precedentes(i)) + 1}"
        + "".join(f", pièce précédente en erreur d'un côté" for j in
                  precedentes(i) if ("erreur" in avant[j]) != ("erreur" in apres[j]))
        + ")")
    print(f"  {genre} n° {i}{ou} : {corpus[i].get('composition', '?')}"
          f" ; positions {positions(p)}")
if cas_f:
    with open(cas_f, "w", encoding="utf-8") as f:
        for genre, (i, p) in montres:
            cas = {"id": i, "genre": genre, "positions": p,
                   "text": corpus[i]["text"]}
            if precedentes(i):
                cas["avant_dans_le_dossier"] = [corpus[j]["text"]
                                                for j in precedentes(i)]
            f.write(json.dumps(cas, ensure_ascii=False) + "\n")
sys.exit(1 if graves else 0)
PY
  local code=$?
  case "$code" in 0|1) return "$code" ;; *) return 2 ;; esac
}

if [ -n "$PREDICTIONS" ]; then
  [ $# -eq 3 ] || usage
  comparer "$1" "$2" "$3"
  exit $?
fi

[ $# -eq 2 ] || usage
[[ "$N" =~ ^[1-9][0-9]*$ && "$GRAINE" =~ ^[0-9]+$ ]] || usage
AVANT=$1
APRES=$2
for rev in "$AVANT" "$APRES"; do
  git -C "$RACINE_DEPOT" rev-parse --verify --quiet "$rev^{commit}" > /dev/null \
    || echec "révision inconnue"
done

TMP=$(mktemp -d)
nettoie() {
  git -C "$RACINE_DEPOT" worktree remove --force "$TMP/avant" > /dev/null 2>&1
  git -C "$RACINE_DEPOT" worktree remove --force "$TMP/apres" > /dev/null 2>&1
  git -C "$RACINE_DEPOT" worktree prune > /dev/null 2>&1
  rm -rf "$TMP"
}
trap nettoie EXIT

DEBUT=$(date +%s)
# Le même outil (celui à côté de ce script) rejoue les deux arbres : seule la
# révision du moteur varie, même si une révision est antérieure à l'outil.
OUTIL=$RACINE_DEPOT/packages/ecluse_redact/tool/compare_aleatoire.dart
[ -f "$OUTIL" ] || echec "outil Dart absent"
for t in "avant:$AVANT" "apres:$APRES"; do
  wt=$TMP/${t%%:*}
  git -C "$RACINE_DEPOT" worktree add --detach "$wt" "${t#*:}" > /dev/null 2>&1 \
    || echec "arbre de travail impossible"
  mkdir -p "$wt/packages/ecluse_redact/tool"
  cp "$OUTIL" "$wt/packages/ecluse_redact/tool/compare_aleatoire.dart"
  (cd "$wt" && dart pub get > "$TMP/pub_${t%%:*}.log" 2>&1) \
    || echec "dart pub get a échoué (${t%%:*})"
done
echo "avant : $(git -C "$TMP/avant" rev-parse --short HEAD) ; après : $(git -C "$TMP/apres" rev-parse --short HEAD) ; graine $GRAINE"

(cd "$TMP/apres/packages/ecluse_redact" \
  && dart run tool/compare_aleatoire.dart "$GENERE" "$N" "$GRAINE" "$TMP/corpus.jsonl" \
  > "$TMP/genere.log" 2>&1) || echec "génération"

rejoue() { # ARBRE : écrit $TMP/pred_ARBRE.jsonl
  (cd "$TMP/$1/packages/ecluse_redact" \
    && dart run tool/compare_aleatoire.dart rejoue "$TMP/corpus.jsonl" \
      "$TMP/pred_$1.jsonl" > "$TMP/rejeu_$1.log" 2>&1)
}
rejoue avant &
PID_AV=$!
rejoue apres &
PID_AP=$!
wait "$PID_AV" || echec "rejeu avant"
wait "$PID_AP" || echec "rejeu après"

comparer "$TMP/corpus.jsonl" "$TMP/pred_avant.jsonl" "$TMP/pred_apres.jsonl"
CODE=$?
echo "durée : $(( $(date +%s) - DEBUT )) s"
exit "$CODE"
