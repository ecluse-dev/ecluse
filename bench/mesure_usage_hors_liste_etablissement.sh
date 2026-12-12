#!/usr/bin/env bash
# Mesure P2-608 en une commande, depuis la racine du dépôt (après
# `melos bootstrap`). Usage : bash bench/mesure_usage_hors_liste_etablissement.sh [graine]
# Chemin `Ecluse.redact` sans option ; lib/ n'est jamais modifié.
set -Eeuo pipefail
export PATH="$PATH:/opt/dart-sdk/bin:$HOME/.pub-cache/bin"
SEED="${1:-42}"
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
python3 bench/mesure_usage_hors_liste_etablissement.py generer --seed "$SEED" --out "$T/textes.jsonl"
dart --packages=.dart_tool/package_config.json bench/run_spans.dart "$T/textes.jsonl" "$T/spans.jsonl" < /dev/null
python3 bench/mesure_usage_hors_liste_etablissement.py score "$T/textes.jsonl" "$T/spans.jsonl"
