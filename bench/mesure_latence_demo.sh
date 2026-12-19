#!/usr/bin/env bash
# Latence de bout en bout de la démo selon la taille et le format (P2-758).
#
#   bash bench/mesure_latence_demo.sh [passes] [graine]
#
# Génère les 12 documents synthétiques (1, 5, 20, 50 pages ; txt, docx, pdf ;
# `generate_documents_latence.py`, graine explicite, défaut 42), puis lance
# `packages/ecluse_demo/tool/mesure_latence.dart` (défaut : 5 passes), qui
# sert la démo sur 127.0.0.1 (port libre, réponse du LLM simulée, aucun autre
# réseau) et chronomètre chaque étape. Sortie : TSV sur la sortie standard,
# jamais un texte ni une valeur. Les lignes « Écluse démo : … » du serveur
# (comptes seulement) sont filtrées.
set -uo pipefail
ICI=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
export PATH="$PATH:/opt/dart-sdk/bin:$HOME/.pub-cache/bin"
PASSES=${1:-5}
GRAINE=${2:-42}
DOCS=$(mktemp -d)
trap 'rm -rf "$DOCS"' EXIT
python3 "$ICI/generate_documents_latence.py" --out "$DOCS" --seed "$GRAINE" >&2 || exit 2
cd "$ICI/../packages/ecluse_demo" || exit 2
dart run tool/mesure_latence.dart "$DOCS" "$PASSES" | grep -v '^Écluse démo'
