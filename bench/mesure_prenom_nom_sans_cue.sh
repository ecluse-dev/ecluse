#!/usr/bin/env bash
# Mesure P2-424 : prénom + patronyme sans civilité laissé en clair.
# Mesure seulement : rien n'est corrigé, aucun fichier versionné n'est écrit.
#
#     bash bench/mesure_prenom_nom_sans_cue.sh        # depuis la racine du dépôt
#
# Chemin mesuré : `Ecluse.redact` (via `run_redact_bench.dart`), c'est-à-dire ce
# que reçoit le LLM, sans puis avec l'option `prenomsInsee`. Corpus : ceux que
# `etat.sh` rejoue déjà, mêmes générateurs, graine 42, plus un petit témoin écrit
# par `mesure_prenom_nom_sans_cue.py --genere-sonde`. Corpus laissés de côté :
# civilité (annotation en `mentions`, toutes avec civilité), courriers (adresses
# seulement), dossiers (rejeu par dossier, autre chemin) (les quatre formes de la
# fiche, noms inventés ; ce témoin n'est pas une fréquence).
# Un générateur ou un rejeu qui échoue arrête la mesure (règle 4) : jamais de
# chiffre produit sur un corpus manquant. Sortie : comptes et identifiants de
# document seulement, jamais un texte.
set -Eeuo pipefail
trap 'echo "ÉCHEC : ligne $LINENO (code $?)"' ERR
export PATH="$PATH:/opt/dart-sdk/bin:$HOME/.pub-cache/bin"
R=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
B=$R/bench
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
mkdir -p "$T/flou"

python3 "$B/generate_corpus.py" --n 1000 --seed 42 --out "$T/v3.jsonl" > /dev/null
python3 "$B/generate_corpus_flou.py" --n 400 --seed 42 --out-dir "$T/flou" > /dev/null
python3 "$B/generate_corpus_tournures_personne.py" --seed 42 --out "$T/tournures_personne.jsonl" > /dev/null
python3 "$B/mesure_prenom_nom_sans_cue.py" --genere-sonde "$T/sonde.jsonl"

NOMS=(v3 flou_realiste flou_adversarial tournures_personne témoin_quatre_formes)
CORPUS=("$T/v3.jsonl" "$T/flou/corpus_flou_realiste.jsonl" "$T/flou/corpus_flou_adversarial.jsonl"
  "$T/tournures_personne.jsonl" "$T/sonde.jsonl")

SPECS=()
for i in "${!NOMS[@]}"; do
  n=${NOMS[$i]}
  c=${CORPUS[$i]}
  [ -s "$c" ] || { echo "ÉCHEC : corpus $n absent ou vide"; exit 1; }
  (cd "$R/packages/ecluse_redact" \
    && dart run bin/run_redact_bench.dart "$c" "$T/pred_sans_$n.jsonl" < /dev/null > /dev/null 2> "$T/err.txt") \
    || { echo "ÉCHEC : rejeu sans prenomsInsee, $n"; exit 1; }
  (cd "$R/packages/ecluse_redact" \
    && dart run bin/run_redact_bench.dart --prenoms-insee "$c" "$T/pred_avec_$n.jsonl" < /dev/null > /dev/null 2> "$T/err.txt") \
    || { echo "ÉCHEC : rejeu avec prenomsInsee, $n"; exit 1; }
  SPECS+=("$n=$c:$T/pred_sans_$n.jsonl:$T/pred_avec_$n.jsonl")
done

python3 "$B/mesure_prenom_nom_sans_cue.py" "${SPECS[@]}"
