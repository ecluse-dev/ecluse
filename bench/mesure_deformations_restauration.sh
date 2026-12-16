#!/usr/bin/env bash
# Mesure P2-635 en une commande, depuis la racine du dépôt (après
# `melos bootstrap`). Usage : bash bench/mesure_deformations_restauration.sh [graine]
# Déformations de jetons simulées (aucun appel à un LLM, aucun réseau), puis
# `Ecluse.restore` et `Ecluse.restoreAvecRapport` ; lib/ n'est jamais modifié.
# Les fichiers de travail (valeurs synthétiques de la table) restent dans un
# répertoire temporaire effacé en sortie. Un générateur ou un rejeu qui échoue
# arrête la mesure : jamais de chiffre sur un corpus manquant.
set -Eeuo pipefail
trap 'echo "ÉCHEC : ligne $LINENO (code $?)"' ERR
export PATH="$PATH:/opt/dart-sdk/bin:$HOME/.pub-cache/bin"
SEED="${1:-42}"
B=bench
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT

python3 $B/generate_corpus.py --n 1000 --seed 42 --out "$T/reference.jsonl" > /dev/null
python3 $B/generate_corpus_patronyme_repete.py --seed 42 --out "$T/noms.jsonl" > /dev/null
python3 $B/generate_deformations_restauration.py entree --reference "$T/reference.jsonl" \
  --noms "$T/noms.jsonl" --out "$T/entree.jsonl"
[ -s "$T/entree.jsonl" ] || { echo "ÉCHEC : entrée vide"; exit 1; }
dart --packages=.dart_tool/package_config.json $B/mesure_deformations_restauration.dart \
  masque "$T/entree.jsonl" "$T/masque.jsonl" < /dev/null
python3 $B/generate_deformations_restauration.py cas --masque "$T/masque.jsonl" \
  --seed "$SEED" --out "$T/cas.jsonl"
[ -s "$T/cas.jsonl" ] || { echo "ÉCHEC : aucun cas"; exit 1; }
dart --packages=.dart_tool/package_config.json $B/mesure_deformations_restauration.dart \
  restaure "$T/cas.jsonl" "$T/restaure.jsonl" < /dev/null
python3 $B/score_deformations_restauration.py "$T/restaure.jsonl"
