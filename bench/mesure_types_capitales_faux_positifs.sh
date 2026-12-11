#!/usr/bin/env bash
# Mesure P2-542 en une commande, depuis la racine du dépôt (après
# `melos bootstrap`). Usage : bash bench/mesure_types_capitales_faux_positifs.sh [graine]
# L'extension est appliquée dans un arbre de travail jeté : lib/ du dépôt
# n'est jamais modifié.
set -Eeuo pipefail
SEED="${1:-42}"
R=$(pwd)
export PATH="$PATH:/opt/dart-sdk/bin:$HOME/.pub-cache/bin"
T=$(mktemp -d)
W="$T/arbre"
trap 'git worktree remove --force "$W" >/dev/null 2>&1 || true; rm -rf "$T"' EXIT
python3 bench/mesure_types_capitales_faux_positifs.py generer --seed "$SEED" --out "$T/temoins.jsonl" >&2
dart --packages=.dart_tool/package_config.json bench/run_spans.dart "$T/temoins.jsonl" "$T/sans.jsonl" < /dev/null
git worktree add --detach "$W" HEAD >&2
(cd "$W" && git apply "$R/bench/etablissement_types_capitales_extension.patch" \
  && melos bootstrap >&2 \
  && cp "$R/bench/run_spans.dart" bench/run_spans.dart \
  && dart --packages=.dart_tool/package_config.json bench/run_spans.dart "$T/temoins.jsonl" "$T/avec.jsonl" < /dev/null)
python3 bench/mesure_types_capitales_faux_positifs.py score "$T/temoins.jsonl" "$T/sans.jsonl" "$T/avec.jsonl"
