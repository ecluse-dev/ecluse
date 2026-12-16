#!/usr/bin/env bash
# Protocole de la spec P2-399 § 5 en une commande (P2-656), depuis la racine du
# dépôt, après `melos bootstrap` :
#
#   ECLUSE_BANC_LLM=anthropic ECLUSE_BANC_MODELE=<modèle exact> \
#     ANTHROPIC_API_KEY=<clé> bash bench/protocole_variantes_llm.sh [répétitions]
#
# ECLUSE_BANC_LLM : anthropic | openai | gemini | ollama (réseau), ou simule |
# simule-point (local, sans réseau). Clé lue dans ANTHROPIC_API_KEY,
# OPENAI_API_KEY ou GEMINI_API_KEY ; aucune pour ollama. Options :
# ECLUSE_BANC_TEMPERATURE, ECLUSE_BANC_URL (openai et ollama seulement).
# Répétitions : 3 par défaut (minimum du § 5) ; 108 documents × 3 conditions
# × répétitions appels au LLM.
#
# Les fichiers de travail (valeurs synthétiques, réponses du LLM) restent dans
# un répertoire temporaire effacé en sortie. Un appel qui échoue arrête tout :
# jamais de tableau sur des réponses manquantes.
set -Eeuo pipefail
trap 'echo "ÉCHEC : ligne $LINENO (code $?)"' ERR
export PATH="$PATH:/opt/dart-sdk/bin:$HOME/.pub-cache/bin"
REP="${1:-3}"
B=bench
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT

python3 $B/generate_corpus_patronyme_repete.py --seed 42 --out "$T/noms.jsonl" > /dev/null
python3 $B/protocole_variantes_llm.py selection --corpus "$T/noms.jsonl" --seed 42 \
  --out "$T/selection.jsonl"
dart --packages=.dart_tool/package_config.json $B/protocole_variantes_llm.dart \
  prepare "$T/selection.jsonl" "$T/prepare.jsonl" < /dev/null
python3 $B/protocole_variantes_llm.py appels --prepare "$T/prepare.jsonl" \
  --repetitions "$REP" --out "$T/cas.jsonl" --meta "$T/meta.json"
dart --packages=.dart_tool/package_config.json $B/protocole_variantes_llm.dart \
  restaure "$T/cas.jsonl" "$T/restaure.jsonl" < /dev/null
python3 $B/protocole_variantes_llm.py score --restaure "$T/restaure.jsonl" \
  --meta "$T/meta.json"
