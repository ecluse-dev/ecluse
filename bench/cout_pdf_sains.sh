#!/usr/bin/env bash
# Coût de lecture des PDF sains entre deux révisions (P2-547).
#
#   bash bench/cout_pdf_sains.sh <révision de référence> <révision mesurée> [graine]
#
# Exemple (fiche P2-547 : `main` avant P2-502 contre `main` à jour) :
#   bash bench/cout_pdf_sains.sh aced107^ origin/main 42
#
# Principe : deux arbres de travail temporaires (`git worktree`, détachés),
# amorcés par `melos bootstrap` ; `bench/mesure_cout_pdf.dart` de la
# révision MESURÉE est compilé dans chacun (même programme de mesure, seul
# `ecluse_ingest` varie). Les PDF sont générés une fois
# (`generate_pdfs_sains.py` de la révision mesurée, graine explicite), puis
# chaque PDF est lu dans son propre processus, 3 passes, sous
# `ulimit -v 3,5 Go` et un délai de 60 s, d'abord sur la référence puis sur
# la révision. `cout_pdf_sains.py` fait le tableau et la liste des écarts.
#
# Sortie : noms de fichiers synthétiques et nombres seulement.
# Code de sortie : celui de `cout_pdf_sains.py` (0 aucun écart, 1 écarts
# listés, 2 échec) ; 2 aussi si un arbre ne peut pas être préparé.
set -uo pipefail

ICI=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
export PATH="$PATH:/opt/dart-sdk/bin:$HOME/.pub-cache/bin"

if [ $# -lt 2 ] || [ $# -gt 3 ]; then
  echo "usage : cout_pdf_sains.sh <révision de référence> <révision mesurée> [graine]"
  exit 2
fi
REF=$1
REV=$2
GRAINE=${3:-42}

TMP=$(mktemp -d)
nettoyer() {
  for a in "$TMP/ref" "$TMP/rev"; do
    [ -d "$a" ] && git -C "$ICI/.." worktree remove --force "$a" >/dev/null 2>&1
  done
  rm -rf "$TMP"
}
trap nettoyer EXIT

preparer() {
  local rev=$1 arbre=$2
  git -C "$ICI/.." worktree add --detach "$arbre" "$rev" >/dev/null 2>&1 \
    || { echo "ÉCHEC : révision $rev introuvable"; return 1; }
  (cd "$arbre" && melos bootstrap >/dev/null 2>&1) \
    || { echo "ÉCHEC : melos bootstrap ($rev)"; return 1; }
  cp "$ICI/mesure_cout_pdf.dart" "$arbre/bench/mesure_cout_pdf_p2_547.dart"
  (cd "$arbre" && dart compile exe \
      --packages=.dart_tool/package_config.json \
      bench/mesure_cout_pdf_p2_547.dart -o "$arbre.mesure" >/dev/null 2>&1) \
    || { echo "ÉCHEC : compilation de la mesure ($rev)"; return 1; }
}

preparer "$REF" "$TMP/ref" || exit 2
preparer "$REV" "$TMP/rev" || exit 2
echo "référence : $(git -C "$ICI/.." rev-parse --short "$REF") ; mesurée : $(git -C "$ICI/.." rev-parse --short "$REV") ; graine $GRAINE" >&2

python3 "$ICI/generate_pdfs_sains.py" --out "$TMP/pdf" --seed "$GRAINE" >&2 \
  || { echo "ÉCHEC : génération"; exit 2; }

mesurer() {
  local exe=$1 sortie=$2 f nom ligne
  : > "$sortie"
  for f in "$TMP"/pdf/*.pdf; do
    nom=$(basename "$f")
    ligne=$( (ulimit -v 3670016; timeout 60 "$exe" "$f" 3) 2>/dev/null)
    case $? in
      0) echo "$ligne" >> "$sortie" ;;
      124) printf '%s\tdelai_60s\n' "$nom" >> "$sortie" ;;
      *) printf '%s\tplantage\n' "$nom" >> "$sortie" ;;
    esac
  done
}

mesurer "$TMP/ref.mesure" "$TMP/ref.tsv"
mesurer "$TMP/rev.mesure" "$TMP/rev.tsv"
python3 "$ICI/cout_pdf_sains.py" "$TMP/ref.tsv" "$TMP/rev.tsv"
