#!/usr/bin/env bash
# Mesure P2-558 en une commande, depuis la racine du dépôt (après
# `melos bootstrap`). Usage : bash bench/mesure_regle_902_par_forme.sh [fusion]
# `fusion` : commit de fusion de #902 (défaut 0dc6a61). Les rejeux se font
# dans deux arbres jetables (parent et fusion) ; lib/ du dépôt n'est jamais
# modifié. Durée : quelques minutes.
set -Eeuo pipefail
R=$(pwd)
export PATH="$PATH:/opt/dart-sdk/bin:$HOME/.pub-cache/bin"
FUSION=$(git rev-parse "${1:-0dc6a61}")
PARENT=$(git rev-parse "$FUSION^")
T=$(mktemp -d)
trap 'for w in "$T/avant" "$T/apres"; do git worktree remove --force "$w" >/dev/null 2>&1 || true; done; rm -rf "$T"' EXIT
mkdir -p "$T/corpus" "$T/avant_pred" "$T/apres_pred"
python3 bench/generate_corpus_flou.py --n 400 --seed 42 --out-dir "$T/corpus" >&2
python3 bench/variantes_casse.py "$T"/corpus/corpus_flou_{realiste,adversarial,temoin}.jsonl >&2
python3 bench/generate_corpus_faux_amis_prenoms.py --n 400 --seed 42 --out "$T/corpus/corpus_flou_fauxamis.jsonl" >&2
# Témoin durci élargi de P2-268 (comme etat.sh) : 5 000 documents sans donnée.
python3 bench/generate_corpus_ocr.py --n 1 --n-dur 1000 --seed 42 --out "$T/brut.jsonl" >&2
python3 -c '
import json, sys
with open(sys.argv[2], "w", encoding="utf-8") as f:
    for l in open(sys.argv[1], encoding="utf-8"):
        if json.loads(l)["presentation"] == "temoin_dur":
            f.write(l)
' "$T/brut.jsonl" "$T/corpus/corpus_flou_temoin_dur.jsonl"
# Vrais noms en tête de ligne (fabriqués, avec annotation) : sans lui, aucun
# corpus du flou ne contient de nom de cette forme.
python3 bench/mesure_regle_902_par_forme.py generer --seed 42 --out "$T/corpus/corpus_flou_nom_tete.jsonl" >&2
NOMS="realiste adversarial temoin realiste_minuscules adversarial_minuscules temoin_minuscules realiste_majuscules adversarial_majuscules temoin_majuscules realiste_phrase adversarial_phrase temoin_phrase fauxamis"
LISTE=""
for c in $NOMS temoin_dur nom_tete; do LISTE="$LISTE corpus_flou_$c"; done
for etat in avant:"$PARENT" apres:"$FUSION"; do
  nom=${etat%%:*}; sha=${etat#*:}
  git worktree add --detach "$T/$nom" "$sha" >&2
  (cd "$T/$nom" && melos bootstrap >&2)
  for c in $LISTE; do
    (cd "$T/$nom/packages/ecluse_redact" && dart run bin/run_redact_bench.dart "$T/corpus/$c.jsonl" "$T/${nom}_pred/$c.jsonl" < /dev/null >&2 2>&1)
  done
done
python3 bench/mesure_regle_902_par_forme.py --corpus-dir "$T/corpus" \
  --avant-dir "$T/avant_pred" --apres-dir "$T/apres_pred" --noms $LISTE
