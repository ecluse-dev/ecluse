#!/usr/bin/env bash
# Garde de couverture (P2-356) : dit, document par document, si la révision
# APRES masque moins que la révision AVANT.
#
#   bash bench/garde_couverture.sh <révision avant> <révision après>
#   bash bench/garde_couverture.sh --arbres <arbre avant> <arbre après>
#   bash bench/garde_couverture.sh --liste <révision avant> <révision après>
#   bash bench/garde_couverture.sh --liste --arbres <arbre avant> <arbre après>
#
# `--liste` (P2-486, en tête) ajoute, sous chaque jeu où un document change,
# la liste COMPLÈTE des identifiants moins / plus masqués (la sortie par défaut
# n'en montre que dix, et n'est pas modifiée). Toujours des identifiants.
#
# Pourquoi : P2-351 et P2-352 ont été trouvées par hasard, une correction ayant
# fait passer en clair des caractères que l'ancienne version masquait. La
# comparaison de `comparaison_couverture.py` se faisait à la main. Cette garde
# la rend systématique.
#
# Principe. Deux arbres de travail temporaires (`git worktree`, détachés) ;
# les corpus synthétiques (graine 42) sont générés UNE fois, avec les
# générateurs de la révision APRES, et rejoués à l'identique sur les deux
# arbres : seule la révision du moteur varie. Le rejeu passe par
# `run_redact_bench.dart` (ou `run_dossiers_bench.dart --dossier`), donc par
# `Ecluse.redact` : c'est le chemin que reçoit le LLM, pas le moteur seul.
# Puis `comparaison_couverture.py --arbres` compare. Le mode `--arbres` saute
# le rejeu et compare deux arbres de prédictions déjà produits (c'est ce que
# testent les tests unitaires).
#
# Limite (écrite aussi dans bench/README.md) : la garde ne voit que ce que les
# corpus contiennent. Un défaut sans corpus qui le provoque lui échappe.
#
# Tranches (P2-1882). `GARDE_PROCESSUS=N` (défaut 2) : N rejeux à la fois, les
# deux arbres confondus ; 2 est le débit d'avant (un par arbre). Les corpus
# d'un appel par document, plus longs que `GARDE_TRANCHE` lignes (défaut 5000),
# sont coupés et leurs prédictions recollées dans l'ordre. Un corpus de
# dossiers n'est jamais coupé : son état passe d'un document au suivant. Une
# tranche qui échoue fait échouer le jeu, donc la garde (code 2).
# `GARDE_TEMPS=1` ajoute les dix jeux les plus longs (noms et secondes).
#
# Sortie : uniquement des comptes et des identifiants de document, jamais un
# texte (les journaux de rejeu restent dans un dossier temporaire, supprimé).
# Code de sortie : 0 aucun document moins masqué ; 1 au moins un ; 2 si un
# rejeu, une génération ou une comparaison échoue (règle 4 : jamais 0 sur un
# échec, y compris un document sans prédiction).
set -uo pipefail

ICI=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
RACINE_DEPOT=$(cd "$ICI/.." && pwd)
export PATH="$PATH:/opt/dart-sdk/bin:$HOME/.pub-cache/bin"

echec() { echo "ÉCHEC : $*"; }
usage() {
  echo "usage : garde_couverture.sh [--liste] <révision avant> <révision après>"
  echo "        garde_couverture.sh [--liste] --arbres <arbre avant> <arbre après>"
}

# Option `--liste` (P2-486) : seulement en tête ; vide = comportement inchangé.
LISTE=""
PROCESSUS=${GARDE_PROCESSUS:-2}
TRANCHE=${GARDE_TRANCHE:-5000}
for n in "$PROCESSUS" "$TRANCHE"; do
  [[ "$n" =~ ^[1-9][0-9]*$ ]] \
    || { echec "GARDE_PROCESSUS et GARDE_TRANCHE : entiers positifs"; exit 2; }
done
if [ "${1:-}" = "--liste" ]; then
  LISTE=1
  shift
fi

# comparer AV AP : vérifie la complétude puis compare. Rend 0, 1 ou 2.
comparer() {
  local av=$1 ap=$2 sortie code
  [ -d "$av/bench" ] && [ -d "$ap/bench" ] || { echec "arbre absent"; return 2; }
  python3 -I - "$av" "$ap" <<'PY' || return 2
import glob, json, os, sys

av, ap = sys.argv[1], sys.argv[2]
jeux = 0
erreurs = 0
for dossier in ("flou", "qi", "dossiers", "patho", "transcrit"):
    for chemin in sorted(glob.glob(f"{av}/bench/{dossier}/pred_*.jsonl")):
        nom = os.path.basename(chemin)
        corpus = os.path.join(os.path.dirname(chemin),
                              nom.replace("pred_", "corpus_", 1))
        autre = os.path.join(ap, "bench", dossier, nom)
        if not os.path.exists(corpus):
            print(f"ÉCHEC : {dossier}/{nom} : corpus absent")
            erreurs += 1
            continue
        ids = {json.loads(l)["id"] for l in open(corpus, encoding="utf-8")
               if l.strip()}
        for cote, fichier in (("avant", chemin), ("après", autre)):
            if not os.path.exists(fichier):
                print(f"ÉCHEC : {dossier}/{nom} : prédictions {cote} absentes")
                erreurs += 1
                break
            vus = {json.loads(l)["id"] for l in open(fichier, encoding="utf-8")
                   if l.strip()}
            if vus != ids:
                print(f"ÉCHEC : {dossier}/{nom} : prédictions {cote} "
                      f"incomplètes ({len(ids - vus)} documents sans "
                      f"prédiction, {len(vus - ids)} inconnus)")
                erreurs += 1
                break
        else:
            jeux += 1
if jeux == 0 and erreurs == 0:
    print("ÉCHEC : aucun jeu à comparer")
    erreurs += 1
print(f"jeux comparés : {jeux}")
sys.exit(2 if erreurs else 0)
PY
  sortie=$(python3 -I "$ICI/comparaison_couverture.py" ${LISTE:+--liste} --arbres "$av" "$ap")
  code=$?
  printf '%s\n' "$sortie"
  case "$code" in 0|1) return "$code" ;; *) return 2 ;; esac
}

if [ "${1:-}" = "--arbres" ]; then
  [ $# -eq 3 ] || { usage; exit 2; }
  comparer "$2" "$3"
  exit $?
fi
[ $# -eq 2 ] || { usage; exit 2; }

AVANT=$1
APRES=$2
for rev in "$AVANT" "$APRES"; do
  git -C "$RACINE_DEPOT" rev-parse --verify --quiet "$rev^{commit}" > /dev/null \
    || { echec "révision inconnue"; exit 2; }
done

TMP=$(mktemp -d)
WT_AV=$TMP/avant
WT_AP=$TMP/apres
nettoie() {
  git -C "$RACINE_DEPOT" worktree remove --force "$WT_AV" > /dev/null 2>&1
  git -C "$RACINE_DEPOT" worktree remove --force "$WT_AP" > /dev/null 2>&1
  git -C "$RACINE_DEPOT" worktree prune > /dev/null 2>&1
  rm -rf "$TMP"
}
trap nettoie EXIT

DEBUT=$(date +%s)
for t in "$WT_AV:$AVANT" "$WT_AP:$APRES"; do
  git -C "$RACINE_DEPOT" worktree add --detach "${t%%:*}" "${t#*:}" > /dev/null 2>&1 \
    || { echec "arbre de travail impossible"; exit 2; }
  (cd "${t%%:*}" && dart pub get > "$TMP/pub_$(basename "${t%%:*}").log" 2>&1) \
    || { echec "dart pub get a échoué ($(basename "${t%%:*}"))"; exit 2; }
done
echo "avant : $(git -C "$WT_AV" rev-parse --short HEAD) ; après : $(git -C "$WT_AP" rev-parse --short HEAD)"

# --- Compilation du banc (P2-952) ------------------------------------------
# Une fois par arbre, au lieu d'un `dart run` (environ 3 s) par jeu. Les
# exécutables vont dans le dossier temporaire, hors du dépôt. Une compilation
# qui échoue arrête tout (code 2, règle 4) : aucun rejeu n'aurait de sens.
compile_arbre() { # NOM_ARBRE RACINE_DEPOT_ARBRE
  local nom=$1 wt=$2 banc
  mkdir -p "$TMP/exe_$nom"
  for banc in run_redact_bench run_dossiers_bench; do
    (cd "$wt/packages/ecluse_redact" \
      && dart compile exe "bin/$banc.dart" -o "$TMP/exe_$nom/$banc") \
      < /dev/null > "$TMP/compile_${nom}_$banc.log" 2>&1 \
      || { echec "compilation $nom : $banc"; return 2; }
  done
}
compile_arbre avant "$WT_AV" &
PID_AV=$!
compile_arbre apres "$WT_AP" &
PID_AP=$!
CODE_AV=0
CODE_AP=0
wait "$PID_AV" || CODE_AV=$?
wait "$PID_AP" || CODE_AP=$?
[ "$CODE_AV" -eq 0 ] && [ "$CODE_AP" -eq 0 ] || exit 2

# --- Génération des corpus (une fois, générateurs de la révision APRES) -----
G=$TMP/gen            # même disposition que bench/ : G/{flou,qi,...}
JEUX=$TMP/jeux.txt    # dossier|nom|exécuteur|options (une ligne par jeu rejoué)
mkdir -p "$G"/{flou,qi,dossiers,patho,transcrit}
: > "$JEUX"
ECHECS=0
IGNORES=0
BA=$WT_AP/bench
COMMUNES=$WT_AP/packages/ecluse_reference/assets/geo_communes.csv.gz
LOGG=$TMP/generation.log

# gen ÉTIQUETTE COMMANDE… : lance un générateur depuis l'arbre APRES.
gen() {
  local etiquette=$1 script
  shift
  # Un générateur absent de la révision APRES n'existait pas à cette date : le
  # corpus n'a pas de sens pour elle, le jeu est ignoré (et dit). Un
  # générateur présent qui échoue, lui, est un échec (code 2).
  for script in "$@"; do
    case "$script" in
      *.py)
        if [ ! -f "$BA/$script" ]; then
          echo "jeu ignoré (générateur absent de la révision après) : $etiquette"
          IGNORES=$((IGNORES + 1))
          return 1
        fi
        break ;;
    esac
  done
  if ! (cd "$BA" && "$@") >> "$LOGG" 2>&1; then
    echec "génération : $etiquette"
    ECHECS=$((ECHECS + 1))
    return 1
  fi
}
# jeu DOSSIER NOM FICHIER [EXÉCUTEUR] [OPTION] : enregistre un corpus généré.
# Il est copié sous le nom corpus_NOM.jsonl, lu par comparaison_couverture.py.
jeu() {
  local dossier=$1 nom=$2 fichier=$3 exec=${4:-redact} opt=${5:-}
  if [ ! -s "$fichier" ]; then
    echec "génération : corpus $nom absent ou vide"
    ECHECS=$((ECHECS + 1))
    return 1
  fi
  [ "$fichier" -ef "$G/$dossier/corpus_$nom.jsonl" ] \
    || cp "$fichier" "$G/$dossier/corpus_$nom.jsonl"
  echo "$dossier|$nom|$exec|$opt" >> "$JEUX"
}

PY=python3
gen "v3" $PY generate_corpus.py --n 1000 --seed 42 --out "$G/corpus_v3.jsonl" \
  && jeu flou v3 "$G/corpus_v3.jsonl"
gen "transcrit" $PY generate_corpus_transcrit.py --corpus "$G/corpus_v3.jsonl" --seed 42 --out-dir "$G/transcrit" \
  && for v in sans_ponctuation en_lettres double_triple regional zero_o sans_traits_union; do
       jeu transcrit "transcrit_$v" "$G/transcrit/corpus_transcrit_$v.jsonl"
     done
gen "mots-nombres" $PY generate_corpus_mots_nombres.py --n 300 --seed 42 --out "$G/transcrit/mn.jsonl" \
  && jeu transcrit temoin_mots_nombres "$G/transcrit/mn.jsonl"
gen "mots-nombres durci" $PY generate_corpus_mots_nombres_dur.py --n 90 --seed 42 --out "$G/transcrit/mnd.jsonl" \
  && jeu transcrit temoin_mots_nombres_dur "$G/transcrit/mnd.jsonl"
gen "OCR" $PY generate_corpus_ocr.py --n 40 --seed 42 --out "$G/flou/ocr.jsonl" \
  && jeu flou ocr "$G/flou/ocr.jsonl"
gen "OCR clé fausse" $PY generate_corpus_ocr_cle_fausse.py --n 40 --seed 42 --out "$G/flou/ocrcf.jsonl" \
  && jeu flou ocr_cle_fausse "$G/flou/ocrcf.jsonl"
gen "sonde des gardes" $PY generate_sonde_gardes.py --n 40 --seed 42 --out "$G/flou/sonde.jsonl" \
  && jeu flou sonde_gardes "$G/flou/sonde.jsonl" redact --confiance
gen "flou" $PY generate_corpus_flou.py --n 400 --seed 42 --out-dir "$G/flou" \
  && gen "flou, casse" $PY variantes_casse.py "$G"/flou/corpus_flou_{realiste,adversarial,temoin}.jsonl \
  && gen "faux amis" $PY generate_corpus_faux_amis_prenoms.py --n 400 --seed 42 --out "$G/flou/corpus_flou_fauxamis.jsonl" \
  && for c in realiste adversarial temoin realiste_minuscules adversarial_minuscules temoin_minuscules realiste_majuscules adversarial_majuscules temoin_majuscules realiste_phrase adversarial_phrase temoin_phrase fauxamis; do
       jeu flou "flou_$c" "$G/flou/corpus_flou_$c.jsonl"
     done
gen "QI" $PY generate_corpus_qi.py --n 400 --seed 42 --out-dir "$G/qi" \
  && for c in realiste adversarial; do jeu qi "qi_$c" "$G/qi/corpus_qi_$c.jsonl"; done
gen "dossiers" $PY generate_corpus_dossiers.py --n 400 --seed 42 --out-dir "$G/dossiers" \
  && gen "dossiers, casse" $PY variantes_casse.py "$G"/dossiers/corpus_dossiers_{realiste,adversarial,temoin}.jsonl \
  && for c in realiste adversarial temoin realiste_minuscules realiste_majuscules realiste_mixte adversarial_minuscules adversarial_mixte temoin_mixte; do
       jeu dossiers "dossiers_$c" "$G/dossiers/corpus_dossiers_$c.jsonl" dossiers --dossier
     done
gen "pathologies" $PY generate_corpus_pathologies.py --n 300 --seed 42 --out-dir "$G/patho" \
  && for c in indices variantes; do jeu patho "patho_$c" "$G/patho/corpus_pathologies_$c.jsonl"; done
gen "tournures sans nom" $PY generate_corpus_tournures_sans_nom.py --n 400 --seed 42 --out "$G/flou/tsn.jsonl" \
  && jeu flou tournures_sans_nom "$G/flou/tsn.jsonl"
gen "tournures de personne" $PY generate_corpus_tournures_personne.py --seed 42 --out "$G/flou/tp.jsonl" \
  && jeu flou tournures_personne "$G/flou/tp.jsonl"
gen "communes moyennes" $PY generate_corpus_tournures_communes_moyennes.py --seed 42 --out "$G/flou/tcm.jsonl" \
  && jeu flou tournures_communes_moyennes "$G/flou/tcm.jsonl"
gen "prénom + verbe" $PY generate_corpus_prenom_verbe.py --seed 42 --out "$G/flou/pv.jsonl" \
  && jeu flou prenom_verbe "$G/flou/pv.jsonl"
gen "cinq chiffres" $PY generate_corpus_cinq_chiffres.py --n 400 --seed 42 --out "$G/flou/cc.jsonl" \
  && jeu flou cinq_chiffres "$G/flou/cc.jsonl"
gen "déterminant" $PY generate_corpus_determinant.py --n 400 --seed 42 --out "$G/flou/det.jsonl" \
  && jeu flou determinant "$G/flou/det.jsonl"
gen "code postal en tête" $PY generate_corpus_cp_tete.py --n 432 --seed 42 --out "$G/flou/cpt.jsonl" \
  && jeu flou cp_tete "$G/flou/cpt.jsonl"
gen "communes balayage" $PY generate_corpus_cedex.py --balayage --communes "$COMMUNES" --out "$G/flou/cedex.jsonl" \
  && jeu flou cedex_balayage "$G/flou/cedex.jsonl"
gen "communes balayage, capitales" $PY variantes_casse.py "$G/flou/cedex.jsonl" \
  && jeu flou cedex_balayage_majuscules "$G/flou/cedex_majuscules.jsonl"
gen "commune suivie" $PY generate_corpus_commune_suivie.py --n 480 --seed 42 --out "$G/flou/cs.jsonl" \
  && jeu flou commune_suivie "$G/flou/cs.jsonl" \
  && gen "commune suivie, capitales" $PY variantes_casse.py "$G/flou/cs.jsonl" \
  && jeu flou commune_suivie_majuscules "$G/flou/cs_majuscules.jsonl"
gen "sigle du soin + mot" $PY generate_corpus_sigle_soin.py --n 480 --seed 42 --out "$G/flou/ss.jsonl" \
  && jeu flou sigle_soin "$G/flou/ss.jsonl"
gen "mot après particule" $PY generate_corpus_mot_particule.py --n 480 --seed 42 --out "$G/flou/mp.jsonl" \
  && jeu flou mot_particule "$G/flou/mp.jsonl"
gen "communes balayage sans CEDEX" $PY generate_corpus_cedex.py --balayage --cedex sans --communes "$COMMUNES" --out "$G/flou/cedex_sans.jsonl" \
  && gen "communes balayage sans CEDEX, capitales" $PY variantes_casse.py "$G/flou/cedex_sans.jsonl" \
  && jeu flou cedex_balayage_sans_majuscules "$G/flou/cedex_sans_majuscules.jsonl"
gen "liaison finale" $PY generate_corpus_liaison_finale.py --n 480 --seed 42 --out "$G/flou/lf.jsonl" \
  && jeu flou liaison_finale "$G/flou/lf.jsonl"
gen "liaison finale, témoin" $PY generate_corpus_liaison_finale.py --n 480 --seed 42 --temoin --out "$G/flou/lft.jsonl" \
  && jeu flou liaison_finale_temoin "$G/flou/lft.jsonl"
gen "civilité" $PY generate_corpus_civilite.py --seed 42 --out "$G/flou/civ.jsonl" \
  && jeu flou civilite "$G/flou/civ.jsonl"
gen "témoin neutre CEDEX" $PY generate_corpus_neutre_cedex.py --n 400 --seed 42 --out "$G/flou/nc.jsonl" \
  && jeu flou neutre_cedex "$G/flou/nc.jsonl"
gen "commune neutre" $PY generate_corpus_commune_neutre.py --n 400 --seed 42 --out "$G/flou/cn.jsonl" \
  && jeu flou commune_neutre "$G/flou/cn.jsonl"
gen "espaces insécables" $PY generate_corpus_insecable.py --n 400 --seed 42 --out "$G/flou/ins.jsonl" \
  && jeu flou insecable "$G/flou/ins.jsonl"
gen "commune à mot de voie" $PY generate_corpus_commune_voie.py --seed 42 --communes "$COMMUNES" \
    --detecteur "$WT_AP/packages/ecluse_redact/lib/src/heuristics/adresse_detector.dart" --out "$G/flou/cv.jsonl" \
  && jeu flou commune_voie "$G/flou/cv.jsonl"
gen "écritures hors référentiel" $PY ecritures_hors_referentiel.py genere --seed 42 --out "$G/flou/ehr.jsonl" \
  && jeu flou ecritures_hors_referentiel "$G/flou/ehr.jsonl"
gen "courriers" $PY generate_corpus_courriers.py --n 400 --seed 42 --communes "$COMMUNES" --out "$G/flou/cour.jsonl" \
  && jeu flou courriers "$G/flou/cour.jsonl"
gen "mots neutres" $PY generate_corpus_mots_neutres.py --n 400 --seed 42 \
    --mots "$WT_AP/packages/ecluse_redact/lib/src/heuristics/mots_neutres.dart" --out "$G/flou/mn2.jsonl" \
  && jeu flou mots_neutres "$G/flou/mn2.jsonl"
gen "identifiant suivi" $PY generate_corpus_identifiant_suivi.py --n 100 --seed 42 --out "$G/flou/ids.jsonl" \
  && jeu flou identifiant_suivi "$G/flou/ids.jsonl"
gen "libellé fort" $PY generate_corpus_libelle_fort.py --n 50 --seed 42 --out "$G/flou/lib.jsonl" \
  && jeu flou libelle_fort "$G/flou/lib.jsonl" redact --confiance
gen "noms témoins" $PY generate_corpus_noms_temoins.py --seed 42 --out-dir "$G/flou" \
  && for c in noms_trois_mots noms_trois_mots_voisins noms_conjoint noms_coordonnes noms_temoins_usage noms_blancs_et_sauts noms_homonymes noms_casse_ordinaire; do
       jeu flou "$c" "$G/flou/corpus_$c.jsonl"
     done \
  && jeu dossiers noms_restauration "$G/flou/corpus_noms_restauration.jsonl" dossiers --dossier
gen "SIREN" $PY generate_corpus_siren.py --n 400 --seed 42 --out-dir "$G/flou" \
  && jeu flou siren "$G/flou/corpus_siren.jsonl" redact --confiance \
  && jeu flou finess_pendant "$G/flou/corpus_finess_pendant.jsonl" redact --confiance

NB_JEUX=$(wc -l < "$JEUX" | tr -d ' ')
echo "corpus générés : $NB_JEUX jeux, $IGNORES ignorés (générateur absent), $ECHECS échecs de génération"

# --- Rejeu sur les deux arbres (en parallèle, par tranches) -----------------
# Les prédictions vont dans RACINE/bench/<dossier>/pred_<nom>.jsonl, avec une
# copie du corpus à côté : c'est la disposition lue par comparaison_couverture.
# Une tranche est une ligne « arbre|dossier|nom|exécuteur|option|numéro ».
PARTS=$TMP/parts
TACHES=$TMP/taches.txt
mkdir -p "$PARTS"
: > "$TACHES"
while IFS='|' read -r dossier jeu_nom exec opt; do
  corpus=$G/$dossier/corpus_$jeu_nom.jsonl
  if [ "$exec" = dossiers ]; then
    cp "$corpus" "$PARTS/$jeu_nom.corpus.0000"
  else
    split -l "$TRANCHE" -d -a 4 "$corpus" "$PARTS/$jeu_nom.corpus." \
      || { echec "découpage : $jeu_nom"; exit 2; }
  fi
  for c in "$PARTS/$jeu_nom.corpus."*; do
    for nom in avant apres; do
      echo "$nom|$dossier|$jeu_nom|$exec|$opt|${c##*.}" >> "$TACHES"
    done
  done
done < "$JEUX"

rejoue_tranche() { # ARBRE DOSSIER JEU EXÉCUTEUR OPTION NUMÉRO
  local nom=$1 jeu_nom=$3 exec=$4 opt=$5 num=$6 wt debut cmd
  case "$nom" in avant) wt=$WT_AV ;; *) wt=$WT_AP ;; esac
  case "$exec" in
    dossiers) cmd=("$TMP/exe_$nom/run_dossiers_bench" "$opt") ;;
    *) cmd=("$TMP/exe_$nom/run_redact_bench" ${opt:+"$opt"}) ;;
  esac
  debut=$(date +%s)
  (cd "$wt/packages/ecluse_redact" \
    && "${cmd[@]}" "$PARTS/$jeu_nom.corpus.$num" \
      "$PARTS/$nom.$jeu_nom.pred.$num" < /dev/null) \
    > "$TMP/rejeu_${nom}_$jeu_nom.$num.log" 2>&1 \
    || touch "$PARTS/$nom.$jeu_nom.echec"
  echo "$jeu_nom $(( $(date +%s) - debut ))" >> "$TMP/temps.txt"
}
EN_COURS=0
while IFS='|' read -r nom dossier jeu_nom exec opt num; do
  rejoue_tranche "$nom" "$dossier" "$jeu_nom" "$exec" "$opt" "$num" &
  EN_COURS=$((EN_COURS + 1))
  if [ "$EN_COURS" -ge "$PROCESSUS" ]; then
    wait -n
    EN_COURS=$((EN_COURS - 1))
  fi
done < "$TACHES"
wait

for nom in avant apres; do
  while IFS='|' read -r dossier jeu_nom exec opt; do
    mkdir -p "$TMP/${nom}_pred/bench/$dossier"
    cp "$G/$dossier/corpus_$jeu_nom.jsonl" \
      "$TMP/${nom}_pred/bench/$dossier/corpus_$jeu_nom.jsonl"
    # Pas de fichier de prédictions pour un jeu dont une tranche a échoué.
    if [ -e "$PARTS/$nom.$jeu_nom.echec" ]; then
      echo "$jeu_nom" >> "$TMP/echecs_$nom.txt"
    else
      cat "$PARTS/$nom.$jeu_nom.pred."* \
        > "$TMP/${nom}_pred/bench/$dossier/pred_$jeu_nom.jsonl" \
        || echo "$jeu_nom" >> "$TMP/echecs_$nom.txt"
    fi
  done < "$JEUX"
done
if [ -n "${GARDE_TEMPS:-}" ]; then
  echo "jeux les plus longs (secondes, deux arbres) :"
  awk '{t[$1]+=$2} END {for (j in t) print t[j], j}' "$TMP/temps.txt" \
    | sort -rn | head -10
fi

REJEUX_ECHOUES=0
for c in avant apres; do
  if [ -s "$TMP/echecs_$c.txt" ]; then
    echo "ÉCHEC : rejeu $c : $(wc -l < "$TMP/echecs_$c.txt" | tr -d ' ') jeux ($(paste -sd, "$TMP/echecs_$c.txt"))"
    REJEUX_ECHOUES=1
  fi
done

comparer "$TMP/avant_pred" "$TMP/apres_pred"
CODE=$?
echo "durée : $(( $(date +%s) - DEBUT )) s"
if [ "$ECHECS" -ne 0 ] || [ "$REJEUX_ECHOUES" -ne 0 ]; then
  echo "ÉCHEC : génération ou rejeu incomplet, résultat non fiable (code 2)"
  exit 2
fi
exit "$CODE"
