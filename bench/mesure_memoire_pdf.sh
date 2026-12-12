#!/usr/bin/env bash
# Mesure de mémoire et de temps de PDF synthétiques (P2-578, P2-582, P2-583),
# en une commande depuis la racine du dépôt (après `melos bootstrap`). Ne
# modifie pas lib/.
#
#   bash bench/mesure_memoire_pdf.sh <script.py> [graine] [passes] [options du tableau]
#
# <script.py> est un générateur de la forme `generer --out --seed` /
# `tableau DOSSIER MESURES.tsv`, par exemple
# `bench/mesure_memoire_type3_peinture.py`. Chaque PDF est lu dans son propre
# processus (`bench/mesure_memoire_pdf.dart`, chemin `ingestPdf`, ce n'est pas
# `Ecluse.redact`), deux fois : avec le budget de lexèmes de `main`, puis avec
# le budget levé. `ulimit -v` 3,5 Go et délai de 60 s par lecture. Sortie :
# tableaux Markdown, nombres et noms de fichiers synthétiques seulement.
set -uo pipefail
ICI=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
export PATH="$PATH:/opt/dart-sdk/bin:$HOME/.pub-cache/bin"
SCRIPT=${1:?script python manquant}
GRAINE=${2:-42}
PASSES=${3:-1}
shift 3 2>/dev/null || shift $#
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
cd "$ICI/.." || exit 2
dart compile exe --packages=.dart_tool/package_config.json \
  bench/mesure_memoire_pdf.dart -o "$TMP/mesure" >/dev/null 2>&1 \
  || { echo "ÉCHEC : compilation de la mesure"; exit 2; }
python3 "$SCRIPT" generer --out "$TMP/pdf" --seed "$GRAINE" >&2 || exit 2
echo "révision $(git rev-parse --short HEAD) ; graine $GRAINE ; $PASSES passes ; $(nproc) coeurs" >&2
: > "$TMP/mesures.tsv"
for f in "$TMP"/pdf/*.pdf; do
  nom=$(basename "$f")
  for mode in defaut leve; do
    ligne=$( (ulimit -v 3670016; timeout 60 "$TMP/mesure" "$f" "$PASSES" "$mode") 2>/dev/null)
    case $? in
      0) echo "$ligne" | awk -F'\t' -v m="$mode" 'BEGIN{OFS="\t"} {print $1, m, $2, $3, $4}' >> "$TMP/mesures.tsv" ;;
      124) printf '%s\t%s\tdelai_60s\n' "$nom" "$mode" >> "$TMP/mesures.tsv" ;;
      *) printf '%s\t%s\tplantage\n' "$nom" "$mode" >> "$TMP/mesures.tsv" ;;
    esac
  done
done
[ -n "${GARDE_MESURES:-}" ] && cp "$TMP/mesures.tsv" "$GARDE_MESURES"
python3 "$SCRIPT" tableau "$TMP/pdf" "$TMP/mesures.tsv" "$@"
