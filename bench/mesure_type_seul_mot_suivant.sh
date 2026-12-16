#!/usr/bin/env bash
# Mesure P2-631 : jeton d'établissement posé sur un type seul et mots voisins
# avalés (chemin `Ecluse.redact`). Depuis la racine du dépôt, après
# `melos bootstrap` : bash bench/mesure_type_seul_mot_suivant.sh [graine]
set -euo pipefail
SEED="${1:-42}"
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
python3 bench/generate_corpus_etablissement_sans_sigle.py --seed "$SEED" --out "$T/corpus.jsonl"
dart --packages=.dart_tool/package_config.json bench/run_masque_mapping.dart "$T/corpus.jsonl" "$T/sortie.jsonl"
python3 bench/mesure_type_seul_mot_suivant.py "$T/corpus.jsonl" "$T/sortie.jsonl"
