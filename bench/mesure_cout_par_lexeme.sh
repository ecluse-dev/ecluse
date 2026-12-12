#!/usr/bin/env bash
# Coût par lexème exécuté, par famille (P2-571), en une commande depuis la
# racine du dépôt (après `melos bootstrap`). Ne modifie pas lib/.
#
#   bash bench/mesure_cout_par_lexeme.sh [graine] [passes]
#
# Chemin mesuré : `ingestFile` seul (bench/mesure_cout_pdf.dart), un PDF par
# processus, minimum de [passes] passes (défaut 5), sous `ulimit -v 3,5 Go`
# et un délai de 60 s. Sortie : tableaux Markdown, nombres et noms de
# fichiers synthétiques seulement.
set -uo pipefail
ICI=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
export PATH="$PATH:/opt/dart-sdk/bin:$HOME/.pub-cache/bin"
GRAINE=${1:-42}
PASSES=${2:-5}
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
cd "$ICI/.." || exit 2
dart compile exe --packages=.dart_tool/package_config.json \
  bench/mesure_cout_pdf.dart -o "$TMP/mesure" >/dev/null 2>&1 \
  || { echo "ÉCHEC : compilation de la mesure"; exit 2; }
python3 "$ICI/mesure_cout_par_lexeme.py" generer --out "$TMP/pdf" \
  --seed "$GRAINE" >&2 || exit 2
echo "révision $(git rev-parse --short HEAD) ; graine $GRAINE ; $PASSES passes ; $(nproc) coeurs" >&2
: > "$TMP/mesures.tsv"
for f in "$TMP"/pdf/*.pdf; do
  nom=$(basename "$f")
  ligne=$( (ulimit -v 3670016; timeout 60 "$TMP/mesure" "$f" "$PASSES") 2>/dev/null)
  case $? in
    0) echo "$ligne" >> "$TMP/mesures.tsv" ;;
    124) printf '%s\tdelai_60s\n' "$nom" >> "$TMP/mesures.tsv" ;;
    *) printf '%s\tplantage\n' "$nom" >> "$TMP/mesures.tsv" ;;
  esac
done
python3 "$ICI/mesure_cout_par_lexeme.py" tableau "$TMP/pdf" "$TMP/mesures.tsv"
