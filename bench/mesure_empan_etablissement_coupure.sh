#!/usr/bin/env bash
# Mesure P2-549 en une commande, depuis la racine du dépôt (après
# `melos bootstrap`). Usage : bash bench/mesure_empan_etablissement_coupure.sh [graine]
set -Eeuo pipefail
SEED="${1:-42}"
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
python3 bench/mesure_empan_etablissement_coupure.py generer --seed "$SEED" --out "$T/temoins.jsonl"
dart --packages=.dart_tool/package_config.json bench/run_spans.dart "$T/temoins.jsonl" "$T/spans.jsonl" < /dev/null
python3 bench/mesure_empan_etablissement_coupure.py score "$T/temoins.jsonl" "$T/spans.jsonl"
