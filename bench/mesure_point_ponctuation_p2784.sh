#!/usr/bin/env bash
# Mesure P2-784 : mots voisins masqués en trop quand « point » est dicté comme
# ponctuation à côté d'un e-mail dicté (« prénom point nom arobase domaine
# point org »). Chemin du produit : `Ecluse.redact` sans option (ce que reçoit
# le LLM). Ne corrige rien. Depuis la racine du dépôt :
#     bash bench/mesure_point_ponctuation_p2784.sh [graine]
# Les fichiers vont dans bench/transcrit/ (non versionné).
set -Eeuo pipefail
R=$(pwd)
SEED=${1:-42}
D="$R/bench/transcrit"
mkdir -p "$D"
python3 - "$SEED" "$D" <<'PY'
import json, random, sys
seed, d = int(sys.argv[1]), sys.argv[2]
rng = random.Random(seed)
PRENOMS = ["nadia", "karim", "lucas", "fatou", "yanis", "camille", "mohamed", "sophie"]
NOMS = ["benali", "diallo", "tournier", "schneider", "roux", "colin", "nguyen", "lambert"]
# Mot dicté juste avant ou après l'adresse, en trois sortes (30 mots, 10 par sorte).
MOTS = {
    "etiquette": ["tel", "contact", "adresse", "mail", "objet", "motif", "service", "dossier", "unité", "poste"],
    "jour": ["lundi", "mardi", "mercredi", "jeudi", "vendredi", "samedi", "dimanche", "demain", "hier", "ce soir"],
    "sigle": ["ehpad", "chu", "cmp", "ime", "esat", "samsah", "uhcd", "cada", "sessad", "mas"],
}
def mel(ext):
    return f"{rng.choice(PRENOMS)} point {rng.choice(NOMS)} arobase example point {ext}"
for position, ext in [("avant", "org"), ("apres_org", "org"), ("apres_ch", "ch")]:
    with open(f"{d}/corpus_point_{position}.jsonl", "w", encoding="utf-8") as f:
        i = 0
        for sorte, mots in MOTS.items():
            for mot in mots:
                m = mel(ext)
                if position == "avant":
                    texte, voisin = f"{mot} point {m}", mot
                else:
                    texte, voisin = f"{m} point {mot} rappeler", mot
                debut = texte.index(voisin) if position == "avant" else texte.index(f"point {voisin}") + 6
                f.write(json.dumps({"id": i, "text": texte, "sorte": sorte,
                                    "voisin": [debut, debut + len(voisin)], "entities": []},
                                   ensure_ascii=False) + "\n")
                i += 1
PY
for p in avant apres_org apres_ch; do
  c="$D/corpus_point_$p.jsonl"
  o="$D/pred_point_$p.jsonl"
  (cd "$R/packages/ecluse_redact" && dart run bin/run_redact_bench.dart --confiance "$c" "$o" < /dev/null > /dev/null)
  echo "## voisin $p (graine $SEED)"
  python3 - "$c" "$o" <<'PY'
import json, sys
corpus = [json.loads(l) for l in open(sys.argv[1], encoding="utf-8")]
pred = {d["id"]: d for d in map(json.loads, open(sys.argv[2], encoding="utf-8"))}
tot = {}
for doc in corpus:
    a, b = doc["voisin"]
    couvert = set()
    for e in pred[doc["id"]].get("entities", []):
        couvert.update(range(e["start"], e["end"]))
    masque = any(i in couvert for i in range(a, b))
    n, k = tot.get(doc["sorte"], (0, 0))
    tot[doc["sorte"]] = (n + 1, k + masque)
total = sum(n for n, _ in tot.values())
dont = sum(k for _, k in tot.values())
print(f"  mot voisin masqué à tort : {dont} / {total}  (" +
      ", ".join(f"{s} {k} / {n}" for s, (n, k) in tot.items()) + ")")
PY
done
