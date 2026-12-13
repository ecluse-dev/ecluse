#!/usr/bin/env bash
# Mesure P2-595 en une commande, depuis la racine du dépôt (après
# `melos bootstrap`). Usage : bash bench/mesure_prenom_inconnu_devant_nom.sh [graine]
# Chemin `Ecluse.redact` (option désactivée, puis `prenomsInsee` actif) ; lib/ n'est
# jamais modifié.
set -Eeuo pipefail
export PATH="$PATH:/opt/dart-sdk/bin:$HOME/.pub-cache/bin"
SEED="${1:-42}"
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
python3 bench/mesure_prenom_inconnu_devant_nom.py inventaire
echo
python3 bench/mesure_prenom_inconnu_devant_nom.py generer --seed "$SEED" --out "$T/temoins.jsonl"
dart --packages=.dart_tool/package_config.json bench/run_spans_prenoms.dart "$T/temoins.jsonl" "$T/spans.jsonl" < /dev/null
python3 bench/mesure_prenom_inconnu_devant_nom.py score "$T/temoins.jsonl" "$T/spans.jsonl"
