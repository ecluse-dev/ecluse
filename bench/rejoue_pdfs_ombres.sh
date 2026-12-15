#!/usr/bin/env bash
# Rejoue (P2-624) les PDF d'ombres de `generate_pdfs_ombres.py` sur l'arbre
# courant : verdict et durée de `ingestFile` (ingestion seule, aucun
# détecteur, chemin de `bench/mesure_cout_pdf.dart`), comparés à
# `expected.json`. Depuis la racine du dépôt après `melos bootstrap` :
#     bash bench/rejoue_pdfs_ombres.sh [graine]
# Sort en erreur si un verdict diffère ou si un refus dépasse 2 s (la durée
# dépend de la machine : elle est imprimée, jamais jugée pour les `lu`).
set -Eeuo pipefail
trap 'echo "ÉCHEC : ligne $LINENO (code $?)"' ERR
export PATH="$PATH:/opt/dart-sdk/bin:$HOME/.pub-cache/bin"
SEED="${1:-42}"
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
python3 bench/generate_pdfs_ombres.py --out "$T/pdf" --seed "$SEED"
dart compile exe --packages=.dart_tool/package_config.json \
  bench/mesure_cout_pdf.dart -o "$T/mesure" > /dev/null
python3 - "$T" <<'PY'
import json, os, subprocess, sys
t = sys.argv[1]
attendu = json.load(open(os.path.join(t, "pdf", "expected.json")))["fichiers"]
echecs = 0
print("%-62s %-24s %-24s %8s %6s" % ("fichier", "attendu", "obtenu", "ms", "Mo"))
for nom in sorted(attendu):
    sortie = subprocess.run([os.path.join(t, "mesure"), os.path.join(t, "pdf", nom), "3"],
                            capture_output=True, text=True, check=True).stdout.strip()
    _, verdict, ms, mo = sortie.split("\t")
    att = attendu[nom]["verdict_attendu"]
    ok = verdict == att and (att == "lu" or float(ms) < 2000)
    echecs += not ok
    print("%-62s %-24s %-24s %8s %6s %s" % (nom, att, verdict, ms, mo, "" if ok else "ÉCART"))
if echecs:
    print("ÉCHEC : %d fichier(s) hors verdict ou refus trop lent" % echecs)
    sys.exit(1)
PY
