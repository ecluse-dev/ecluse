#!/usr/bin/env bash
# Mesure P2-623 en une commande, depuis la racine du dépôt (après
# `melos bootstrap`). Usage : bash bench/mesure_nom_seul_milieu_phrase.sh [graine]
# Chemin `Ecluse.redact` sans option ; lib/ n'est jamais modifié. Un
# générateur ou un rejeu qui échoue arrête la mesure : jamais de chiffre sur
# un corpus manquant.
set -Eeuo pipefail
trap 'echo "ÉCHEC : ligne $LINENO (code $?)"' ERR
export PATH="$PATH:/opt/dart-sdk/bin:$HOME/.pub-cache/bin"
SEED="${1:-42}"
B=bench
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
mkdir -p "$T/flou"

python3 $B/mesure_nom_seul_milieu_phrase.py generer --seed "$SEED" --out "$T/temoins.jsonl"
dart --packages=.dart_tool/package_config.json $B/run_spans.dart "$T/temoins.jsonl" "$T/spans_t.jsonl" < /dev/null
python3 $B/mesure_nom_seul_milieu_phrase.py score-temoins "$T/temoins.jsonl" "$T/spans_t.jsonl"
echo

python3 $B/generate_corpus.py --n 1000 --seed 42 --out "$T/reference.jsonl" > /dev/null
python3 $B/generate_corpus_flou.py --n 400 --seed 42 --out-dir "$T/flou" > /dev/null
python3 $B/generate_corpus_tournures_personne.py --seed 42 --out "$T/tournures.jsonl" > /dev/null
SPECS=()
for spec in "reference=$T/reference.jsonl" "flou_realiste=$T/flou/corpus_flou_realiste.jsonl" \
  "flou_adversarial=$T/flou/corpus_flou_adversarial.jsonl" "tournures_personne=$T/tournures.jsonl"; do
  n=${spec%%=*}
  c=${spec#*=}
  [ -s "$c" ] || { echo "ÉCHEC : corpus $n absent ou vide"; exit 1; }
  dart --packages=.dart_tool/package_config.json $B/run_spans.dart "$c" "$T/spans_$n.jsonl" < /dev/null
  SPECS+=("$n=$c:$T/spans_$n.jsonl")
done
python3 $B/mesure_nom_seul_milieu_phrase.py score-corpus "${SPECS[@]}"
python3 $B/mesure_nom_seul_milieu_phrase.py prose
