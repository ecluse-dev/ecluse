#!/usr/bin/env bash
# Mesure P2-560 en une commande, depuis la racine du dépôt (après
# `melos bootstrap`). Usage : bash bench/mesure_etablissement_article_variantes.sh [graine] [graine_noms]
set -Eeuo pipefail
SEED="${1:-42}"
SEED_NOMS="${2:-43}"
export PATH="$PATH:/opt/dart-sdk/bin:$HOME/.pub-cache/bin"
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
python3 bench/mesure_etablissement_article_variantes.py generer --seed "$SEED" --seed-noms "$SEED_NOMS" --out "$T/temoins.jsonl" >&2
dart --packages=.dart_tool/package_config.json bench/run_spans.dart "$T/temoins.jsonl" "$T/spans.jsonl" < /dev/null >&2
python3 bench/mesure_etablissement_article_variantes.py score "$T/temoins.jsonl" "$T/spans.jsonl" --seed-noms "$SEED_NOMS"
