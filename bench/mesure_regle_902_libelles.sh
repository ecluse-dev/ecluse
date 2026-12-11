#!/usr/bin/env bash
# Mesure P2-559 en une commande, depuis la racine du dépôt (après
# `melos bootstrap`). Usage : bash bench/mesure_regle_902_libelles.sh [graine] [fusion]
# `fusion` : commit de fusion de #902 (défaut 0dc6a61). L'arbre mesuré est
# l'arbre courant ; le parent de la fusion est rejoué dans un arbre jetable
# pour attribuer les empans à la règle. lib/ n'est jamais modifié.
set -Eeuo pipefail
R=$(pwd)
export PATH="$PATH:/opt/dart-sdk/bin:$HOME/.pub-cache/bin"
SEED="${1:-42}"
PARENT=$(git rev-parse "$(git rev-parse "${2:-0dc6a61}")^")
T=$(mktemp -d)
trap 'git worktree remove --force "$T/avant" >/dev/null 2>&1 || true; rm -rf "$T"' EXIT
python3 bench/mesure_regle_902_libelles.py generer --seed "$SEED" --out "$T/libelles.jsonl" >&2
python3 bench/mesure_regle_902_libelles.py generer-noms --seed "$SEED" --out "$T/noms.jsonl" >&2
(cd "$R/packages/ecluse_redact" && for c in libelles noms; do
  dart run bin/run_redact_bench.dart "$T/$c.jsonl" "$T/apres_$c.jsonl" < /dev/null >&2 2>&1
done)
git worktree add --detach "$T/avant" "$PARENT" >&2
(cd "$T/avant" && melos bootstrap >&2)
(cd "$T/avant/packages/ecluse_redact" && dart run bin/run_redact_bench.dart "$T/libelles.jsonl" "$T/avant_libelles.jsonl" < /dev/null >&2 2>&1)
python3 bench/mesure_regle_902_libelles.py score "$T/libelles.jsonl" "$T/avant_libelles.jsonl" "$T/apres_libelles.jsonl"
echo
echo "### Contrôle : vrais noms aux mêmes séparateurs (arbre mesuré)"
echo
python3 bench/mesure_regle_902_libelles.py noms "$T/noms.jsonl" "$T/apres_noms.jsonl"
