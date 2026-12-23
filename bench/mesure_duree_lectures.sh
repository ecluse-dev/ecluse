#!/usr/bin/env bash
# P2-998 : durée de `Ecluse.redact`, révision AVANT contre APRES, puis part de
# chaque lecture sur APRES (copie instrumentée, jetable).
# Usage, depuis la racine : bash bench/mesure_duree_lectures.sh [AVANT] [APRES]
# Machine au repos. Les arbres et exécutables sont hors du dépôt.
set -euo pipefail
AVANT=${1:-a596cfe}
APRES=${2:-5b70e6e9}
R=$(pwd)
T=$(mktemp -d)
trap 'for a in avant apres instr; do git -C "$R" worktree remove --force "$T/$a" 2>/dev/null || true; done; rm -rf "$T"' EXIT

prepare() { # NOM REVISION
  git worktree add -q --detach "$T/$1" "$2"
  (cd "$T/$1" && dart pub get > /dev/null)
  mkdir -p "$T/$1/packages/ecluse_redact/.dart_tool/m998"
  cp "$R/bench/mesure_duree_lectures.dart" "$T/$1/bench/"
}
compile() { # NOM FICHIER
  (cd "$T/$1" && dart compile exe "packages/ecluse_redact/.dart_tool/m998/$2" -o "$T/exe_$1" > /dev/null)
}
for v in avant apres; do
  rev=$AVANT; [ "$v" = apres ] && rev=$APRES
  prepare "$v" "$rev"
  cp "$R/bench/mesure_duree_lectures.dart" "$T/$v/packages/ecluse_redact/.dart_tool/m998/"
  compile "$v" mesure_duree_lectures.dart
done
prepare instr "$APRES"
(cd "$T/instr" && python3 "$R/bench/mesure_duree_lectures_instr.py" > /dev/null)
compile instr mesure_instr.dart

PROFILS="ordinaire liste tableau capitales titres"
echo "version;profil;pages;dossier;caractères;médiane_ms;entités"
for pages in ${PAGES:-1 10 100}; do for p in $PROFILS; do for d in sans avec; do for v in avant apres; do
  echo "$v;$("$T/exe_$v" "$p" "$pages" "$d" 5)"
done; done; done; done
echo "L;profil;pages;lecture;part_%;appels"
for pages in ${PAGES_INSTR:-10 100}; do for p in $PROFILS; do
  "$T/exe_instr" "$p" "$pages" sans 3
done; done
