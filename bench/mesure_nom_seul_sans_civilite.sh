#!/usr/bin/env bash
# Mesure P2-597 en une commande, depuis la racine du dépôt (après
# `melos bootstrap`). Usage : bash bench/mesure_nom_seul_sans_civilite.sh [graine]
# Chemin `Ecluse.redact` sans option ; lib/ n'est jamais modifié. Corpus de la
# partie B : celui de référence (graine 42, 1000 documents) et deux corpus
# annotés en `nom`, générés comme le fait etat.sh. Un générateur ou un rejeu
# qui échoue arrête la mesure : jamais de chiffre sur un corpus manquant.
set -Eeuo pipefail
trap 'echo "ÉCHEC : ligne $LINENO (code $?)"' ERR
export PATH="$PATH:/opt/dart-sdk/bin:$HOME/.pub-cache/bin"
SEED="${1:-42}"
B=bench
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
mkdir -p "$T/flou"

# Partie A.
python3 $B/mesure_nom_seul_sans_civilite.py generer --seed "$SEED" --out "$T/temoins.jsonl"
dart --packages=.dart_tool/package_config.json $B/run_spans.dart "$T/temoins.jsonl" "$T/spans_a.jsonl" < /dev/null
python3 $B/mesure_nom_seul_sans_civilite.py score-a "$T/temoins.jsonl" "$T/spans_a.jsonl"
echo

# Partie B.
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
python3 $B/mesure_nom_seul_sans_civilite.py score-b "${SPECS[@]}"
echo
python3 $B/mesure_nom_seul_sans_civilite.py prose
