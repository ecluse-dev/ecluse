#!/usr/bin/env bash
# P2-381 (mesure) : FINESS, RPPS et NIR groupés, précédés d'un nombre ou d'une
# date, lus par `Ecluse.redact` (chemin du produit : ce que reçoit le LLM).
# Rien n'est corrigé. Depuis la racine du dépôt :
#     bash bench/mesure_identifiant_groupe.sh DOSSIER_DE_SORTIE [N] [GRAINE]
set -Eeuo pipefail
R=$(pwd)
OUT=${1:?dossier de sortie}
N=${2:-20}
SEED=${3:-42}
mkdir -p "$OUT"
export PATH="$PATH:/opt/dart-sdk/bin:$HOME/.pub-cache/bin"
python3 bench/generate_corpus_identifiant_groupe.py --n "$N" --seed "$SEED" --out "$OUT/corpus.jsonl"
(cd "$R/packages/ecluse_redact" && dart run bin/run_redact_bench.dart "$OUT/corpus.jsonl" "$OUT/pred.jsonl" < /dev/null)
python3 bench/score_identifiant_groupe.py --corpus "$OUT/corpus.jsonl" --pred "$OUT/pred.jsonl" | tee "$OUT/score.txt"
