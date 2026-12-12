#!/usr/bin/env bash
# Mesure P2-584 en une commande, depuis la racine du dépôt (après
# `melos bootstrap`). Usage : bash bench/mesure_reprise_nom_isole.sh [graine]
# Chemin `Ecluse.redact` sans option ; lib/ n'est jamais modifié.
set -Eeuo pipefail
export PATH="$PATH:/opt/dart-sdk/bin:$HOME/.pub-cache/bin"
SEED="${1:-42}"
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
python3 bench/mesure_reprise_nom_isole.py generer --seed "$SEED" --out "$T/temoins.jsonl"
dart --packages=.dart_tool/package_config.json bench/run_spans.dart "$T/temoins.jsonl" "$T/spans.jsonl" < /dev/null
python3 bench/mesure_reprise_nom_isole.py score "$T/temoins.jsonl" "$T/spans.jsonl"
