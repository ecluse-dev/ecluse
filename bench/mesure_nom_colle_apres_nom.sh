#!/usr/bin/env bash
# Mesure P2-606 en une commande, depuis la racine du dépôt (après
# `melos bootstrap`). Usage : bash bench/mesure_nom_colle_apres_nom.sh [graine]
# Chemin `Ecluse.redact` sans option ; lib/ n'est jamais modifié.
set -Eeuo pipefail
trap 'echo "ÉCHEC : ligne $LINENO (code $?)"' ERR
export PATH="$PATH:/opt/dart-sdk/bin:$HOME/.pub-cache/bin"
SEED="${1:-42}"
B=bench
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
python3 $B/mesure_nom_colle_apres_nom.py generer --seed "$SEED" --out "$T/c.jsonl"
[ -s "$T/c.jsonl" ] || { echo "ÉCHEC : corpus vide"; exit 1; }
dart --packages=.dart_tool/package_config.json $B/run_spans.dart "$T/c.jsonl" "$T/s.jsonl" < /dev/null
python3 $B/mesure_nom_colle_apres_nom.py score --seed "$SEED" "$T/c.jsonl" "$T/s.jsonl"
