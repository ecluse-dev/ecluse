#!/usr/bin/env bash
# Mesure P2-768 : texte « dicté » synthétique, part laissée en clair par
# `Ecluse.redact` (chemin du produit, ce que reçoit le LLM), famille par
# famille. Ne corrige rien. Depuis la racine du dépôt :
#     bash bench/mesure_dictee_p2768.sh [graine]
# Les corpus vont dans bench/transcrit/ (non versionné).
set -Eeuo pipefail
R=$(pwd)
SEED=${1:-42}
D="$R/bench/transcrit"
mkdir -p "$D"
python3 "$R/bench/generate_corpus_dictee_p2768.py" --seed "$SEED" --out-dir "$D"
for f in noms_minuscules noms_minuscules_temoin noms_capitale noms_capitale_temoin \
         nir_dicte telephone_dicte dates_adresses sans_ponctuation; do
  c="$D/corpus_dictee_$f.jsonl"
  p="$D/pred_dictee_$f.jsonl"
  (cd "$R/packages/ecluse_redact" && dart run bin/run_redact_bench.dart --confiance "$c" "$p" < /dev/null > /dev/null)
  echo "## $f (graine $SEED)"
  python3 "$R/bench/rappel_structurel.py" --fuite --corpus "$c" --pred "$p"
  python3 - "$c" "$p" <<'PY'
import json, sys
corpus = [json.loads(l) for l in open(sys.argv[1], encoding="utf-8")]
pred = {d["id"]: d for d in map(json.loads, open(sys.argv[2], encoding="utf-8"))}
fuyants = signales = 0
for doc in corpus:
    p = pred[doc["id"]]
    couvert = set()
    for e in p.get("entities", []):
        couvert.update(range(e["start"], e["end"]))
    perdu = any(i not in couvert for e in doc["entities"]
                for i in range(e["start"], e["end"]) if not doc["text"][i].isspace())
    if perdu:
        fuyants += 1
        signales += bool(p.get("a_verifier"))
print(f"  documents avec au moins un caractère en clair : {fuyants} / {len(corpus)}, dont signalés « à vérifier » : {signales}")
PY
done
