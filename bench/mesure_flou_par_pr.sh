#!/usr/bin/env bash
# Mesure P2-548 en une commande, depuis la racine du dépôt (après
# `melos bootstrap`). Usage : bash bench/mesure_flou_par_pr.sh [base]
# `base` : dernier commit qui a régénéré bench/ETAT.md (défaut : celui que
# donne git log). Les rejeux se font dans un arbre de travail jeté ; lib/ du
# dépôt n'est jamais modifié. Durée : environ une minute par état distinct.
set -Eeuo pipefail
R=$(pwd)
export PATH="$PATH:/opt/dart-sdk/bin:$HOME/.pub-cache/bin"
BASE="${1:-$(git log -1 --format=%h -- bench/ETAT.md)}"
T=$(mktemp -d)
W="$T/arbre"
trap 'git worktree remove --force "$W" >/dev/null 2>&1 || true; rm -rf "$T"' EXIT
mkdir -p "$T/corpus"
python3 bench/generate_corpus_flou.py --n 400 --seed 42 --out-dir "$T/corpus" >&2
python3 bench/variantes_casse.py "$T"/corpus/corpus_flou_{realiste,adversarial,temoin}.jsonl >&2
python3 bench/generate_corpus_faux_amis_prenoms.py --n 400 --seed 42 --out "$T/corpus/corpus_flou_fauxamis.jsonl" >&2
git worktree add --detach "$W" HEAD >&2
(cd "$W" && melos bootstrap >&2)
python3 bench/mesure_flou_par_pr.py --base "$BASE" --arbre "$W" \
  --corpus-dir "$T/corpus" --sortie "$T/pred"
