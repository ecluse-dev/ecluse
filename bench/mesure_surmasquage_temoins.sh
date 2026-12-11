#!/usr/bin/env bash
# Mesure P2-533 en une commande, depuis la racine du dépôt (après
# `melos bootstrap`) : génère les témoins (graine 42 par défaut), les passe par
# `Ecluse.redact`, imprime le tableau. Usage : bash bench/mesure_surmasquage_temoins.sh [graine]
set -Eeuo pipefail
SEED="${1:-42}"
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
python3 bench/mesure_surmasquage_temoins.py generer --seed "$SEED" --out "$T/temoins.jsonl"
dart --packages=.dart_tool/package_config.json bench/run_spans.dart "$T/temoins.jsonl" "$T/spans.jsonl" < /dev/null
python3 bench/mesure_surmasquage_temoins.py score "$T/temoins.jsonl" "$T/spans.jsonl"
