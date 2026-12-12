#!/usr/bin/env bash
# Mesure P2-570 en une commande, depuis la racine du dépôt (après
# `melos bootstrap`) : génère les témoins de P2-566 et les textes à trois
# établissements (graine 42 par défaut), les passe par `Ecluse.redact` sans
# option et avec `Dossier(regle: inclusion)` sur l'arbre courant et sur le
# parent de la fusion de #929 (arbre jetable), imprime les tableaux.
# lib/ n'est jamais modifié.
# Usage : bash bench/mesure_inclusion_trois_etablissements.sh [graine] [fusion]
# `fusion` : commit de fusion de #929 (défaut a7da48e).
set -Eeuo pipefail
export PATH="$PATH:/opt/dart-sdk/bin:$HOME/.pub-cache/bin"
SEED="${1:-42}"
PARENT=$(git rev-parse "$(git rev-parse "${2:-a7da48e}")^")
T=$(mktemp -d)
trap 'git worktree remove --force "$T/avant" >/dev/null 2>&1 || true; rm -rf "$T"' EXIT
python3 bench/mesure_inclusion_trois_etablissements.py generer --seed "$SEED" --out "$T/temoins.jsonl"
dart --packages=.dart_tool/package_config.json bench/run_spans.dart "$T/temoins.jsonl" "$T/spans.jsonl" < /dev/null
dart --packages=.dart_tool/package_config.json bench/run_spans_dossier_partage.dart "$T/temoins.jsonl" "$T/spans_partage.jsonl" < /dev/null
git worktree add --detach "$T/avant" "$PARENT" >&2
(cd "$T/avant" && melos bootstrap >&2 \
  && dart --packages=.dart_tool/package_config.json bench/run_spans.dart "$T/temoins.jsonl" "$T/spans_avant.jsonl" < /dev/null)
python3 bench/mesure_inclusion_trois_etablissements.py score "$T/temoins.jsonl" "$T/spans.jsonl" --avant "$T/spans_avant.jsonl" --partage "$T/spans_partage.jsonl"
