#!/usr/bin/env bash
# Mesure P2-413 : rejoue le tableau de bord complet (bench/etat.sh) avec
# l'option `prenomsInsee` ACTIVE PAR DÉFAUT, sans toucher à `main`.
#
# Pourquoi un arbre de travail : le mainteneur doit trancher (décision C de
# agent/specs/P2-406.md) sur des chiffres, pas sur un test isolé. Le correctif
# `bench/prenoms_insee_defaut_mesure.patch` ne vit que dans l'arbre jetable :
# il fait lire l'option par `Ecluse.redact` et `Ecluse.detect` quand la
# variable ECLUSE_PRENOMS_INSEE_DEFAUT désigne le dossier d'assets de
# `ecluse_reference`. Aucun fichier de lib/ du dépôt n'est modifié.
#
# Usage, depuis la racine du dépôt, après `melos bootstrap` et la génération
# de bench/corpus.jsonl :
#     bash bench/rejeu_prenoms_insee.sh [DOSSIER_ARBRE] > etat_prenoms.log 2>&1
# Compter ensuite les différences avec la sortie de `bash bench/etat.sh` sur
# la même révision (le temps total est celui de `time` ci-dessous).
set -Eeuo pipefail
R=$(pwd)
T=${1:-$R/../ecluse-prenoms-insee}
if [ ! -e "$T/.git" ]; then
  git worktree add --detach "$T" HEAD >&2
fi
cd "$T"
git apply --check "$R/bench/prenoms_insee_defaut_mesure.patch" 2>/dev/null \
  && git apply "$R/bench/prenoms_insee_defaut_mesure.patch"
export PATH="$PATH:/opt/dart-sdk/bin:$HOME/.pub-cache/bin"
melos bootstrap >&2
cp "$R/bench/corpus.jsonl" bench/corpus.jsonl
export ECLUSE_PRENOMS_INSEE_DEFAUT="$T/packages/ecluse_reference/assets"
echo "# option prenomsInsee active par défaut (arbre de travail $T)"
time bash bench/etat.sh
