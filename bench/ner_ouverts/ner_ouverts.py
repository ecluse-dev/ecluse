#!/usr/bin/env python3
"""Mesure de trois NER ouverts contre `Ecluse.redact` (P2-889, P2-893).

Deux commandes, mode d'emploi dans `LISEZMOI.md` :

  telecharger  : seule commande qui utilise le réseau. Révision et SHA-256 de
                 chaque fichier sont lus dans `modeles.json` ; une valeur vide
                 ou différente est un refus. `--relever` lit ces valeurs chez
                 l'éditeur et les écrit dans `modeles.json`, à relire avant de
                 télécharger.
  mesurer      : aucun appel réseau (bloqué dans le processus). Choisit le
                 seuil sur la graine 7, puis mesure une fois sur la graine 42
                 et rend le verdict des cinq conditions de la décision 250.
                 Corpus : les corpus flous, le corpus de décision de P2-892 et,
                 pour la seule condition 3, ceux de P2-910 ; les empreintes
                 publiées sont vérifiées avant la mesure.

Les corpus, le format des prédictions, l'union et le scoreur sont ceux de
`ner_predict.py` et `score_flou.py`. Aucune intégration : rien n'entre dans
`packages/`. Les modèles restent hors du dépôt. Aucune sortie ne cite un texte
des corpus.
"""

import argparse
import hashlib
import json
import os
import re
import shutil
import socket
import statistics
import subprocess
import sys
import tempfile
import time

ICI = os.path.dirname(os.path.abspath(__file__))
BENCH = os.path.dirname(ICI)
RACINE = os.path.dirname(BENCH)
if BENCH not in sys.path:
    sys.path.insert(0, BENCH)

import generate_corpus_decision_ner as generateur  # noqa: E402
from ner_predict import (CORPUS, fusionner, lire_jsonl, memoire_mo,  # noqa: E402
                         taille_dossier, union)
from score_flou import load, score  # noqa: E402

MANIFESTE = os.path.join(ICI, "modeles.json")
MODELES = os.path.join(os.path.expanduser("~"), ".ecluse_ner_modeles")
SORTIES = os.path.join(BENCH, "flou", "ner_ouverts")
GRAINE_REGLAGE = 7
GRAINE_MESURE = 42
N_DOCUMENTS = 400
SEUILS = tuple(i / 20 for i in range(2, 19))  # 0,10 à 0,90

# Corpus de décision (P2-892) et empreintes écrites dans
# `agent/specs/P2-892.md`, à 400 documents : un corpus différent est un refus.
DECISION = ("decision", "decision_temoin")
EMPREINTES = {
    ("decision", 42):
        "6a0254647d3f3d806335d11391eb92143b916b7f4a47331d08e3e4c7d34c43ff",
    ("decision_temoin", 42):
        "4b5d077e8a2d6fdaa80d4248521e41077948c8c7fb495e0a268a2e7415ae047b",
    ("decision", 7):
        "c5b9094fff1d265885405129bad36efcddb24020df40b6714da8dfb1613c4082",
    ("decision_temoin", 7):
        "7f933bf9c00cc7840011194d07d94435eb24a7802cf7087eea192d3e7ebc2732",
}
TOUS = CORPUS + DECISION
# Corpus par type (P2-910), graine 42 seulement : ils ne servent qu'à la
# condition « aucun recul », jamais au choix du seuil. Empreintes de
# `agent/specs/P2-910.md`.
TYPES = {
    "types_ordinaire":
        "741ef2095d5ba5d829cc7aff8c17f18c5a88141493a1e40e216aaa73ef1db906",
    "types_rare":
        "32ea3d59919c3b9f2570ef94a67bbb9f77abb20ff771f4ff5d62d6bb9b776f72",
}

# Décision 250 : les bornes des cinq conditions du GO.
TEMOINS = ("decision_temoin", "temoin")
PART_TEMOINS_MAX_POUR_CENT = 1
TAILLE_MAX_MO = 300
P95_MAX_MS = 2000
MOTS_LATENCE = 1000
N_LATENCE = 30

# Au-delà, GLiNER tronque le texte sans le dire : on découpe (en mots et
# signes), avec recouvrement.
MOTS_PAR_MORCEAU = 300
RECOUVREMENT = 64

# Étiquettes demandées à GLiNER2 (prises dans la liste de sa fiche) et leur
# type du corpus. Aucune étiquette d'établissement n'y figure.
ETIQUETTES_GLINER2 = {
    "person": "nom", "full name": "nom", "first name": "nom",
    "last name": "nom", "address": "adresse", "street address": "adresse",
    "city": "adresse", "postal code": "adresse",
    "date of birth": "date_naissance", "phone number": "telephone",
    "email": "email",
}
# Les huit catégories d'OpenAI Privacy Filter. `private_date` couvre toute date
# privée, pas seulement une naissance. Les autres sont gardées telles quelles :
# elles comptent pour la fuite au caractère.
ETIQUETTES_OPENAI = {
    "private_person": "nom", "private_address": "adresse",
    "private_date": "date_naissance", "private_phone": "telephone",
    "private_email": "email",
}
# La civilité reste visible par choix d'Écluse : elle ne compte pas comme une
# fuite de nom.
_CIVILITE = re.compile(
    r"^(?:M\.|Mme|Mlle|Mr|Dr|Pr|Docteur|Professeur|Madame|Monsieur|"
    r"Mademoiselle)\s+")


class Refus(Exception):
    """Motif d'arrêt à message sans contenu de document."""


# --- Manifeste et téléchargement -------------------------------------------

def lire_manifeste(chemin=MANIFESTE):
    with open(chemin, encoding="utf-8") as f:
        return json.load(f)


def entree(manifeste, nom):
    if nom not in manifeste:
        raise Refus(f"modèle inconnu ; connus : {', '.join(sorted(manifeste))}")
    return manifeste[nom]


def verifier_epinglage(e):
    """Refuse un manifeste incomplet ou mal formé."""
    if not re.fullmatch(r"[0-9a-f]{40}", e.get("revision", "")):
        raise Refus(f"{e['depot']} : révision vide ou illisible "
                    "(telecharger --relever)")
    if not e.get("fichiers"):
        raise Refus(f"{e['depot']} : aucun fichier épinglé "
                    "(telecharger --relever)")
    for nom, empreinte in e["fichiers"].items():
        if os.path.isabs(nom) or ".." in nom.replace("\\", "/").split("/"):
            raise Refus(f"{e['depot']} : nom de fichier refusé")
        if not re.fullmatch(r"[0-9a-f]{64}", empreinte):
            raise Refus(f"{e['depot']} : SHA-256 vide ou illisible pour {nom} "
                        "(telecharger --relever)")


def parties(e, dossier):
    """(entrée, dossier) du modèle et, s'il en a un, de son modèle de base."""
    out = [(e, dossier)]
    if "base" in e:
        out.append((e["base"], os.path.join(dossier, "base")))
    return out


def sha256(chemin):
    h = hashlib.sha256()
    with open(chemin, "rb") as f:
        for bloc in iter(lambda: f.read(1 << 20), b""):
            h.update(bloc)
    return h.hexdigest()


def dossier_modele(racine_modeles, nom):
    d = os.path.realpath(os.path.join(racine_modeles, nom))
    depot = os.path.realpath(RACINE)
    if d == depot or d.startswith(depot + os.sep):
        raise Refus("les modèles doivent rester hors du dépôt (--modeles)")
    return d


def verifier_fichiers(e, dossier):
    for partie, ou in parties(e, dossier):
        verifier_epinglage(partie)
        for nom, attendu in partie["fichiers"].items():
            chemin = os.path.join(ou, nom)
            if not os.path.isfile(chemin):
                raise Refus(f"fichier absent : {nom} (telecharger)")
            if sha256(chemin) != attendu:
                raise Refus(f"SHA-256 différent pour {nom}")


def _hub():
    try:
        import huggingface_hub
    except ImportError:
        raise Refus("huggingface_hub absent : "
                    "pip install -r bench/requirements-ner.txt")
    return huggingface_hub


def fichiers_utiles(noms):
    """Racine du dépôt du modèle, plus la configuration de l'encodeur que lit
    gliner2 : ni variantes (`onnx/`, `original/`), ni documentation."""
    return sorted(n for n in noms
                  if n == "encoder_config/config.json" or "/" not in n
                  and n != ".gitattributes" and not n.endswith((".md", ".png")))


def relever(manifeste, nom, chemin=MANIFESTE, hub=None):
    """Écrit dans le manifeste la révision et les SHA-256 lus chez l'éditeur."""
    e = entree(manifeste, nom)
    hub = hub or _hub()
    for partie, _ in parties(e, ""):
        _relever_un(partie, hub)
    with open(chemin, "w", encoding="utf-8") as f:
        json.dump(manifeste, f, indent=2, ensure_ascii=False)
        f.write("\n")


def _relever_un(e, hub):
    info = hub.HfApi().model_info(
        e["depot"], revision=e["revision"] or None, files_metadata=True)
    par_nom = {s.rfilename: s for s in info.siblings}
    voulus = list(e["fichiers"]) or fichiers_utiles(par_nom)
    absents = [n for n in voulus if n not in par_nom]
    if absents:
        raise Refus(f"fichiers absents du dépôt : {', '.join(absents)}")
    empreintes = {}
    with tempfile.TemporaryDirectory() as tmp:
        for n in voulus:
            lfs = par_nom[n].lfs
            empreintes[n] = lfs.sha256 if lfs else sha256(hub.hf_hub_download(
                e["depot"], n, revision=info.sha, local_dir=tmp))
    e["revision"], e["fichiers"] = info.sha, empreintes
    verifier_epinglage(e)


def telecharger(manifeste, nom, racine_modeles, hub=None):
    e = entree(manifeste, nom)
    dossier = dossier_modele(racine_modeles, nom)
    for partie, _ in parties(e, dossier):  # tout vérifier avant tout appel
        verifier_epinglage(partie)
    hub = hub or _hub()
    for partie, ou in parties(e, dossier):
        os.makedirs(ou, exist_ok=True)
        for f, attendu in partie["fichiers"].items():
            hub.hf_hub_download(partie["depot"], f,
                                revision=partie["revision"], local_dir=ou)
            chemin = os.path.join(ou, f)
            if sha256(chemin) != attendu:
                os.remove(chemin)
                raise Refus(f"SHA-256 différent pour {f} : fichier supprimé")
    return dossier


# --- Hors ligne -------------------------------------------------------------

def forcer_hors_ligne():
    """Interdit le réseau à ce processus avant de charger un modèle."""
    for var in ("HF_HUB_OFFLINE", "TRANSFORMERS_OFFLINE",
                "HF_HUB_DISABLE_TELEMETRY"):
        os.environ[var] = "1"

    def refuser(*_args, **_kwargs):
        raise Refus("appel réseau refusé pendant la mesure")

    socket.socket.connect = refuser
    socket.socket.connect_ex = refuser
    socket.socket.sendto = refuser
    socket.create_connection = refuser
    socket.getaddrinfo = refuser


# --- Sorties des modèles → entités du corpus --------------------------------

def entites_gliner2(resultat):
    """`{'entities': {étiquette: [{start, end, confidence}]}}` → entités."""
    out = []
    for etiquette, trouves in resultat["entities"].items():
        for t in trouves:
            if not isinstance(t, dict) or not {"start", "end",
                                               "confidence"} <= t.keys():
                raise Refus("sortie GLiNER2 sans positions ni confiance")
            out.append({"type": ETIQUETTES_GLINER2.get(etiquette, etiquette),
                        "start": int(t["start"]), "end": int(t["end"]),
                        "score": float(t["confidence"])})
    return out


def entites_openai(jetons, texte):
    """Jetons BIOES du pipeline (`aggregation_strategy="none"`) → entités.

    Deux jetons de même catégorie séparés par des blancs sont réunis, sauf si
    le second ouvre une entité (`B-`, `S-`). Le score est le plus faible.
    """
    out = []
    for j in sorted(jetons, key=lambda x: (x["start"], x["end"])):
        prefixe, _, categorie = j["entity"].partition("-")
        if not categorie:
            continue
        type_ = ETIQUETTES_OPENAI.get(categorie, categorie)
        debut, fin = int(j["start"]), int(j["end"])
        while debut < fin and texte[debut].isspace():
            debut += 1
        if debut >= fin:
            continue
        prec = out[-1] if out else None
        if (prec and prec["type"] == type_ and prefixe not in ("B", "S")
                and not texte[prec["end"]:debut].strip()):
            prec["end"] = max(prec["end"], fin)
            prec["score"] = min(prec["score"], float(j["score"]))
        else:
            out.append({"type": type_, "start": debut, "end": fin,
                        "score": float(j["score"])})
    return out


def morceaux(texte):
    """(début, morceau) : le texte entier s'il est court, sinon des tranches qui
    se recouvrent, pour que la fin ne soit pas ignorée en silence."""
    mots = [m.span() for m in re.finditer(r"\w+(?:[-_]\w+)*|\S", texte)]
    if len(mots) <= MOTS_PAR_MORCEAU:
        return [(0, texte)]
    out = []
    for i in range(0, len(mots), MOTS_PAR_MORCEAU - RECOUVREMENT):
        tranche = mots[i:i + MOTS_PAR_MORCEAU]
        debut = tranche[0][0]
        out.append((debut, texte[debut:tranche[-1][1]]))
        if i + MOTS_PAR_MORCEAU >= len(mots):
            break
    return out


def entites_gliner(predire_morceau, texte):
    """Sorties `[{start, end, label, score}]` de GLiNER, ramenées au texte."""
    vues = {}
    for debut, morceau in morceaux(texte):
        for t in predire_morceau(morceau):
            if not {"start", "end", "label", "score"} <= t.keys():
                raise Refus("sortie GLiNER sans positions ni confiance")
            cle = (ETIQUETTES_GLINER2.get(t["label"], t["label"]),
                   debut + int(t["start"]), debut + int(t["end"]))
            vues[cle] = max(vues.get(cle, 0.0), float(t["score"]))
    return [{"type": k[0], "start": k[1], "end": k[2], "score": v}
            for k, v in sorted(vues.items(), key=lambda x: x[0][1:])]


def au_seuil(entites, seuil, texte):
    """Entités d'un document au-dessus du seuil, voisines fusionnées."""
    return fusionner([{k: e[k] for k in ("type", "start", "end")}
                      for e in entites if e["score"] >= seuil], texte)


def charger_gliner2(dossier):
    from gliner2 import GLiNER2
    modele = GLiNER2.from_pretrained(dossier)

    def predire(texte):
        options = dict(threshold=SEUILS[0], include_confidence=True,
                       include_spans=True)
        etiquettes = list(ETIQUETTES_GLINER2)
        if len(texte.split()) <= 300:
            r = modele.extract_entities(texte, etiquettes, **options)
        else:  # sans découpage, la fin serait ignorée en silence
            r = modele.extract_entities_long(
                texte, etiquettes, chunk_size=300, chunk_overlap=64, **options)
        return entites_gliner2(r)

    return predire


def charger_openai(dossier):
    from transformers import (AutoModelForTokenClassification, AutoTokenizer,
                              pipeline)
    tok = AutoTokenizer.from_pretrained(dossier, local_files_only=True)
    if not tok.is_fast:
        raise Refus("tokenizer non « fast » : positions non fiables")
    modele = AutoModelForTokenClassification.from_pretrained(
        dossier, local_files_only=True)
    modele.eval()
    ner = pipeline("token-classification", model=modele, tokenizer=tok,
                   aggregation_strategy="none")

    def predire(texte):
        return entites_openai(ner(texte), texte)

    return predire


def charger_gliner(dossier):
    from gliner import GLiNER
    from transformers import AutoConfig

    # Le dépôt du modèle ne contient pas la configuration de son modèle de
    # base : GLiNER la demanderait au Hub. Elle est lue dans `base/`, vérifiée.
    origine = AutoConfig.from_pretrained

    def locale(_nom, *args, **kwargs):
        return origine(os.path.join(dossier, "base"), *args, **kwargs)

    AutoConfig.from_pretrained = locale
    try:
        modele = GLiNER.from_pretrained(dossier, local_files_only=True)
    finally:
        AutoConfig.from_pretrained = origine
    modele.eval()

    def predire(texte):
        return entites_gliner(
            lambda m: modele.predict_entities(
                m, list(ETIQUETTES_GLINER2), threshold=SEUILS[0]), texte)

    return predire


CHARGEURS = {"gliner2": charger_gliner2, "openai": charger_openai,
             "gliner": charger_gliner}


# --- Mesure -----------------------------------------------------------------

def verifier_decision(dossier, graine):
    """Range le corpus de décision sous le nom des corpus flous, après
    vérification de son empreinte."""
    for c in DECISION:
        source = os.path.join(dossier, f"corpus_{c}_{graine}.jsonl")
        if sha256(source) != EMPREINTES.get((c, graine)):
            raise Refus(f"corpus {c}, graine {graine} : empreinte différente "
                        "de celle de agent/specs/P2-892.md")
        os.replace(source, os.path.join(dossier, f"corpus_flou_{c}.jsonl"))


def preparer_corpus(dossier, graine, n):
    """Génère les corpus et les prédictions d'`Ecluse.redact`.

    Le corpus de décision n'est pris qu'à sa taille figée."""
    os.makedirs(dossier, exist_ok=True)
    subprocess.run(
        [sys.executable, os.path.join(BENCH, "generate_corpus_flou.py"),
         "--n", str(n), "--seed", str(graine), "--out-dir", dossier],
        check=True, stdout=subprocess.DEVNULL)
    if n == N_DOCUMENTS:
        subprocess.run(
            [sys.executable,
             os.path.join(BENCH, "generate_corpus_decision_ner.py"),
             "--n", str(n), "--seed", str(graine), "--out-dir", dossier],
            check=True, stdout=subprocess.DEVNULL)
        verifier_decision(dossier, graine)
    for c in corpus_presents(dossier):
        lancer_ecluse(os.path.join(dossier, f"corpus_flou_{c}.jsonl"),
                      os.path.join(dossier, f"pred_{c}.jsonl"))


def corpus_presents(dossier):
    return [c for c in TOUS if os.path.isfile(
        os.path.join(dossier, f"corpus_flou_{c}.jsonl"))]


def lancer_ecluse(corpus, pred):
    subprocess.run(
        ["dart", "run", "bin/run_redact_bench.dart",
         os.path.abspath(corpus), os.path.abspath(pred)],
        cwd=os.path.join(RACINE, "packages", "ecluse_redact"),
        check=True, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
        shell=(os.name == "nt"))


def predire_corpus(predire, dossier):
    """`{corpus: {id: entités avec score}}` et durées par document (ms)."""
    sorties, durees = {}, []
    for c in corpus_presents(dossier):
        docs = lire_jsonl(os.path.join(dossier, f"corpus_flou_{c}.jsonl"))
        sorties[c] = {}
        for d in docs:
            t0 = time.perf_counter()
            sorties[c][d["id"]] = predire(d["text"])
            durees.append((time.perf_counter() - t0) * 1000)
    return sorties, durees


def ecrire_predictions(sorties, seuil, dossier, modele):
    for c in corpus_presents(dossier):
        docs = lire_jsonl(os.path.join(dossier, f"corpus_flou_{c}.jsonl"))
        pred = os.path.join(dossier, f"pred_ner_{modele}_{c}.jsonl")
        with open(pred, "w", encoding="utf-8") as f:
            for d in docs:
                f.write(json.dumps({"id": d["id"], "entities": au_seuil(
                    sorties[c][d["id"]], seuil, d["text"])}) + "\n")
        union(os.path.join(dossier, f"pred_{c}.jsonl"), pred,
              os.path.join(dossier, f"pred_union_{modele}_{c}.jsonl"))


def erreurs(corpus, preds):
    """(caractères sensibles en clair, masqués hors annotation)."""
    s = score(corpus, preds)
    return sum(s["chars_fuite"].values()), s["chars_pred_hors_gold"]


def touches(preds, corpus):
    """(documents avec au moins une détection, documents)."""
    return (sum(1 for i in corpus if preds.get(i, {}).get("entities")),
            len(corpus))


def admis(n, total):
    """Au plus 1 % des témoins touchés, en entiers : pas d'arrondi."""
    return n * 100 <= total * PART_TEMOINS_MAX_POUR_CENT


def choisir_seuil(sorties, dossier, modele):
    """(seuil, admis) selon la décision 250, sur la graine de réglage.

    Parmi les seuils qui touchent au plus 1 % de CHAQUE témoin, celui où
    l'union laisse le moins de caractères en clair ; à fuite égale, le plus
    haut (le moins de masquages à tort). Les comptes portent sur l'union :
    c'est elle que verrait l'utilisateur. Sans seuil admis : celui dont le
    pire témoin est le moins touché, et `admis` est faux."""
    choix = []
    for seuil in SEUILS:
        ecrire_predictions(sorties, seuil, dossier, modele)
        fuite, pire, ok = 0, 0.0, True
        for c in corpus_presents(dossier):
            corpus = load(os.path.join(dossier, f"corpus_flou_{c}.jsonl"))
            preds = load(os.path.join(
                dossier, f"pred_union_{modele}_{c}.jsonl"))
            if c in TEMOINS:
                n, total = touches(preds, corpus)
                pire = max(pire, n / total)
                ok = ok and admis(n, total)
            else:
                fuite += erreurs(corpus, preds)[0]
        choix.append((not ok, 0.0 if ok else pire, fuite, -seuil))
    meilleur = min(choix)
    return -meilleur[3], not meilleur[0]


# --- Formes, latence et conditions du GO ------------------------------------

def forme_nom(valeur):
    """Forme d'un nom du corpus de décision, lue dans son texte (le corpus ne
    l'écrit pas). Les formes sont celles du générateur."""
    prenoms = generateur.FEMININS + generateur.MASCULINS
    if " dit « " in valeur:
        return "prenom_dit"
    civilite = _CIVILITE.match(valeur)
    if civilite:
        reste = valeur[civilite.end():]
        return ("civ_prenom_nom" if any(reste.startswith(p + " ")
                                        for p in prenoms) else "civ_nom")
    if re.match(r"[^\W\d_]\. ", valeur):
        return "initiale"
    if ", " in valeur:
        return "nom_virgule"
    if valeur in generateur.SURNOMS:
        return "surnom"
    if valeur in prenoms:
        return "prenom"
    for p in prenoms:
        tete = valeur[:-len(p) - 1]
        if valeur.endswith(" " + p) and tete and tete == tete.upper():
            return "NOM_prenom"
    if any(valeur.startswith(p + " ") for p in prenoms):
        return "prenom_nom"
    return "nom_seul"


NOMS_DES_FORMES = {
    "civ_nom": "civilité + nom", "civ_prenom_nom": "civilité + prénom + nom",
    "prenom_nom": "prénom nom", "NOM_prenom": "NOM prénom",
    "nom_virgule": "nom, prénom", "prenom": "prénom seul",
    "nom_seul": "nom seul", "surnom": "surnom seul",
    "prenom_dit": "prénom dit « surnom »", "initiale": "initiale + nom",
}


def forme_adresse(valeur):
    if "\n" in valeur:
        return "sur deux lignes"
    if valeur.startswith("résidence "):
        return "résidence et bâtiment"
    if valeur.startswith(tuple(generateur.LIEUX_DITS)):
        return "lieu-dit ou hameau"
    if " à " in valeur:
        return "numéro, voie à ville"
    if ", " in valeur:
        return "numéro voie, code ville"
    return "voie seule"


def fuites_par_groupe(corpus, preds, groupe):
    """`{groupe: [en clair, sensibles]}` au caractère."""
    out = {}
    for i, doc in corpus.items():
        couvert = {p for e in preds.get(i, {}).get("entities", [])
                   for p in range(e["start"], e["end"])}
        for g in doc["entities"]:
            cle = groupe(g["type"], doc["text"][g["start"]:g["end"]])
            compte = out.setdefault(cle, [0, 0])
            compte[0] += sum(1 for p in range(g["start"], g["end"])
                             if p not in couvert)
            compte[1] += g["end"] - g["start"]
    return out


def groupe_decision(type_, valeur):
    if type_ == "nom":
        return f"nom : {NOMS_DES_FORMES[forme_nom(valeur)]}"
    return f"{type_} : {forme_adresse(valeur)}"


def latences_mille_mots(predire, dossier, n=N_LATENCE):
    """Durées (ms) sur `n` textes d'au moins 1 000 mots, faits des documents
    réalistes mis bout à bout ; un premier passage d'échauffement non compté."""
    textes = [d["text"] for d in lire_jsonl(
        os.path.join(dossier, "corpus_flou_realiste.jsonl"))]
    longs, i = [], 0
    for _ in range(n):
        morceau, mots = [], 0
        while mots < MOTS_LATENCE:
            morceau.append(textes[i % len(textes)])
            mots += len(morceau[-1].split())
            i += 1
        longs.append("\n\n".join(morceau))
    predire(longs[0])
    durees = []
    for texte in longs:
        t0 = time.perf_counter()
        predire(texte)
        durees.append((time.perf_counter() - t0) * 1000)
    return durees


def p95(durees):
    d = sorted(durees)
    return d[max(0, int(round(0.95 * len(d))) - 1)]


def conditions(gain, temoins, reculs, taille_mo, p95_ms):
    """Les cinq lignes (nom, verdict, constat) de la décision 250.

    `gain` : (en clair avec Écluse seule, avec l'union) sur le corpus de
    décision ; `temoins` : `{corpus: (touchés, documents)}` ; `reculs` :
    formes qui fuient davantage avec le NER. Une valeur `None` ou vide vaut
    « non mesuré », jamais « tenu »."""
    def dire(tenu):
        return "tenu" if tenu else "non tenu"

    lignes = []
    if gain is None or gain[0] == 0:
        lignes.append(("1. Gain", "non mesuré",
                       "corpus de décision absent ou sans rien en clair"))
    else:
        lignes.append((
            "1. Gain", dire(2 * gain[1] <= gain[0]),
            f"en clair sur le corpus de décision : {gain[0]} caractères avec "
            f"Écluse seule, {gain[1]} avec le NER ; il en fallait au plus "
            f"{gain[0] // 2}"))
    if not temoins:
        lignes.append(("2. Masquages à tort", "non mesuré", "aucun témoin"))
    else:
        lignes.append((
            "2. Masquages à tort",
            dire(all(admis(*v) for v in temoins.values())),
            "documents témoins avec une détection : " + ", ".join(
                f"{c} {n} / {total}" for c, (n, total) in temoins.items())
            + " ; au plus 1 % de chacun"))
    if reculs is None:
        lignes.append(("3. Aucun recul", "non mesuré",
                       "corpus de décision ou par type absent"))
    else:
        lignes.append((
            "3. Aucun recul", dire(not reculs),
            ("formes qui fuient davantage : " + ", ".join(reculs) if reculs
             else "aucune forme ne fuit davantage")
            + " ; acquis d'avance ici, l'union ne retirant aucun masque : à "
            "revérifier sur l'intégration"))
    if taille_mo is None:
        lignes.append(("4. Taille", "non mesuré", "modèle non pesé"))
    else:
        lignes.append((
            "4. Taille",
            "tenu" if taille_mo <= TAILLE_MAX_MO else "non mesuré",
            f"{taille_mo} Mo tel que téléchargé, non quantifié ; la borne de "
            f"{TAILLE_MAX_MO} Mo porte sur le modèle quantifié"))
    if p95_ms is None:
        lignes.append(("5. Vitesse", "non mesuré", "aucune durée"))
    else:
        lignes.append((
            "5. Vitesse", dire(p95_ms <= P95_MAX_MS),
            f"NER seul, {MOTS_LATENCE} mots : {p95_ms:.0f} ms au 95e "
            f"centile, au plus {P95_MAX_MS} ms ; modèle non quantifié, et ne "
            "vaut que si cette mesure a tourné sur le PC du mainteneur"))
    return lignes


def section_verdict(lignes, seuil_admis):
    verdicts = [v for _, v, _ in lignes]
    if "non tenu" in verdicts:
        conclusion = ("**STOP** : au moins une condition n'est pas tenue "
                      "(décision 250).")
    elif "non mesuré" in verdicts:
        conclusion = ("**Verdict incomplet** : au moins une condition n'est "
                      "pas mesurée ; pas de GO en l'état.")
    else:
        conclusion = ("Les cinq conditions sont tenues par cette mesure. "
                      "Restent à vérifier à la main les conditions B "
                      "(identifiants à clé), D (positions exactes) et F "
                      "(licences) de `agent/specs/P2-01.md`.")
    reglage = "" if seuil_admis else (
        f"\n\nAucun seuil essayé ({SEUILS[0]:.2f} à {SEUILS[-1]:.2f}) ne "
        "touche au plus 1 % des témoins de réglage : le seuil retenu est "
        "seulement le plus proche.")
    return "\n".join(
        ["## Verdict", "", conclusion + reglage, "",
         "« En clair » : caractère sensible que rien ne masque. « Union » ou "
         "« avec le NER » : les masques d'Écluse plus ceux du modèle.", "",
         "| condition | verdict | ce qui a été compté |", "|---|---|---|"]
        + [f"| {n} | {v} | {c} |" for n, v, c in lignes])


def preparer_types(dossier):
    """Génère les corpus par type de P2-910 (graine 42), vérifie leur
    empreinte, et rend `{corpus: chemin}`."""
    os.makedirs(dossier, exist_ok=True)
    subprocess.run(
        [sys.executable,
         os.path.join(BENCH, "generate_corpus_decision_types.py"),
         "--n", str(N_DOCUMENTS), "--seed", str(GRAINE_MESURE),
         "--out-dir", dossier],
        check=True, stdout=subprocess.DEVNULL)
    chemins = {}
    for c, attendu in TYPES.items():
        chemins[c] = os.path.join(dossier, f"corpus_{c}_{GRAINE_MESURE}.jsonl")
        if sha256(chemins[c]) != attendu:
            raise Refus(f"corpus {c} : empreinte différente de celle de "
                        "agent/specs/P2-910.md")
    return chemins


def fuites_par_type(predire, seuil, dossier):
    """`{corpus : type: (en clair Écluse, en clair union, sensibles)}`."""
    out = {}
    for c, chemin in preparer_types(dossier).items():
        ecluse = os.path.join(dossier, f"pred_{c}.jsonl")
        lancer_ecluse(chemin, ecluse)
        ner = os.path.join(dossier, f"pred_ner_{c}.jsonl")
        with open(ner, "w", encoding="utf-8") as f:
            for d in lire_jsonl(chemin):
                f.write(json.dumps({"id": d["id"], "entities": au_seuil(
                    predire(d["text"]), seuil, d["text"])}) + "\n")
        ensemble = os.path.join(dossier, f"pred_union_{c}.jsonl")
        union(ecluse, ner, ensemble)
        corpus = load(chemin)
        seule, avec = (fuites_par_groupe(corpus, load(p), lambda t, _: t)
                       for p in (ecluse, ensemble))
        for t, (clair, total) in sorted(seule.items()):
            out[f"{c} : {t}"] = (clair, avec[t][0], total)
    return out


def formes_du_corpus_de_decision(nom, dossier):
    """`{forme: (en clair Écluse, en clair union, sensibles)}`."""
    corpus = load(os.path.join(dossier, "corpus_flou_decision.jsonl"))
    seule, avec = (
        fuites_par_groupe(corpus, load(os.path.join(dossier, p)),
                          groupe_decision)
        for p in ("pred_decision.jsonl", f"pred_union_{nom}_decision.jsonl"))
    return {k: (seule[k][0], avec[k][0], seule[k][1]) for k in sorted(seule)}


def section_formes(titre, formes, colonne="forme"):
    return "\n".join(
        [f"## {titre}", "",
         f"| {colonne} | en clair, Écluse seule | en clair, avec le NER | "
         "caractères sensibles |", "|---|---|---|---|"]
        + [f"| {k} | {a} | {b} | {total} |"
           for k, (a, b, total) in formes.items()])


def verdict_et_formes(nom, seuil, seuil_admis, dossier, types, taille_mo,
                      p95_ms):
    """Sections de tête du rapport : verdict, puis fuite par forme."""
    presents = corpus_presents(dossier)

    def lire(c, prefixe):
        return (load(os.path.join(dossier, f"corpus_flou_{c}.jsonl")),
                load(os.path.join(dossier, f"{prefixe}{c}.jsonl")))

    temoins = {}
    for c in TEMOINS:
        if c in presents:
            corpus, preds = lire(c, f"pred_union_{nom}_")
            temoins[c] = touches(preds, corpus)
    gain = reculs = formes = None
    if "decision" in presents:
        gain = tuple(erreurs(*lire("decision", p))[0]
                     for p in ("pred_", f"pred_union_{nom}_"))
        formes = formes_du_corpus_de_decision(nom, dossier)
    if formes is not None and types is not None:
        reculs = [k for k, (a, b, _) in {**formes, **types}.items() if b > a]
    sections = [section_verdict(
        conditions(gain, temoins, reculs, taille_mo, p95_ms), seuil_admis)]
    if formes is not None:
        sections.append(section_formes(
            "Fuite par forme de nom et d'adresse (corpus de décision)",
            formes) + "\n\n« M. Nom » est compté en civilité + nom, même "
            "quand « M. » était l'initiale d'un prénom : le texte est le "
            "même.")
    if types is not None:
        sections.append(section_formes(
            "Fuite par type (corpus de P2-910, pour la condition 3)", types,
            "corpus : type"))
    return "\n\n".join(sections)


def noms_rattrapes(corpus, pred_ecluse, pred_union):
    """Noms annotés qu'Écluse laisse en clair (en tout ou partie, civilité
    exclue), et ceux que l'union couvre entièrement ou davantage."""
    fuites = entiers = en_partie = 0
    for i, doc in corpus.items():
        couvert = [
            {p for e in preds.get(i, {}).get("entities", [])
             for p in range(e["start"], e["end"])}
            for preds in (pred_ecluse, pred_union)]
        for g in doc["entities"]:
            if g["type"] != "nom":
                continue
            civilite = _CIVILITE.match(doc["text"][g["start"]:g["end"]])
            debut = g["start"] + (civilite.end() if civilite else 0)
            voulu = {p for p in range(debut, g["end"])
                     if doc["text"][p].isalnum()}
            avant, apres = voulu - couvert[0], voulu - couvert[1]
            if avant:
                fuites += 1
                entiers += not apres
                en_partie += bool(apres) and len(apres) < len(avant)
    return fuites, entiers, en_partie


def rapport(nom, e, seuil, dossier, durees, taille_mo, memoire, verdict):
    """Rapport Markdown : uniquement des comptes."""
    d = sorted(durees)
    lignes = [
        f"# NER ouvert : {e['depot']}", "",
        f"Révision `{e['revision']}`. Seuil {seuil:.2f}, choisi sur la graine "
        f"{GRAINE_REGLAGE}, mesuré sur la graine {GRAINE_MESURE} "
        f"({N_DOCUMENTS} documents par corpus demandés).", "",
        verdict, "", "## Détail", "",
        f"Temps par document : médiane {statistics.median(d):.0f} ms, p95 "
        f"{d[max(0, int(round(0.95 * len(d))) - 1)]:.0f} ms. Disque "
        f"{taille_mo} Mo. Mémoire du processus après mesure : "
        f"{memoire if memoire is not None else 'non mesurée'} Mo.", "",
        "| corpus | prédictions | caractères sensibles en clair | caractères "
        "masqués hors annotation | documents avec détection |",
        "|---|---|---|---|---|",
    ]
    noms = []
    for c in corpus_presents(dossier):
        corpus = load(os.path.join(dossier, f"corpus_flou_{c}.jsonl"))
        chemins = {
            "Ecluse.redact": f"pred_{c}.jsonl",
            "NER seul": f"pred_ner_{nom}_{c}.jsonl",
            "union": f"pred_union_{nom}_{c}.jsonl",
        }
        preds = {k: load(os.path.join(dossier, v)) for k, v in chemins.items()}
        for k, p in preds.items():
            s = score(corpus, p)
            gold = sum(s["chars_gold"].values())
            fuite = sum(s["chars_fuite"].values())
            lignes.append(f"| {c} | {k} | {fuite} / {gold} | "
                          f"{s['chars_pred_hors_gold']} | "
                          f"{touches(p, corpus)[0]} / {len(corpus)} |")
        f, entiers, partie = noms_rattrapes(
            corpus, preds["Ecluse.redact"], preds["union"])
        noms.append(f"- {c} : {f} noms laissés en clair par `Ecluse.redact` ; "
                    f"{entiers} couverts entièrement avec le NER, {partie} "
                    "en partie.")
    return "\n".join(lignes + ["", "## Fuites de noms rattrapées", ""]
                     + noms) + "\n"


def detail_scoreur(nom, dossier):
    """Précision, rappel et F1 par type : la sortie de `score_flou.py`."""
    blocs = []
    for c in corpus_presents(dossier):
        r = subprocess.run(
            [sys.executable, os.path.join(BENCH, "score_flou.py"),
             "--corpus", os.path.join(dossier, f"corpus_flou_{c}.jsonl"),
             "--pred", f"Ecluse={os.path.join(dossier, f'pred_{c}.jsonl')}",
             "--pred", "NER=" + os.path.join(
                 dossier, f"pred_ner_{nom}_{c}.jsonl"),
             "--pred", "Ecluse+NER=" + os.path.join(
                 dossier, f"pred_union_{nom}_{c}.jsonl")],
            check=True, capture_output=True, text=True, encoding="utf-8",
            env={**os.environ, "PYTHONIOENCODING": "utf-8"})
        blocs.append(f"\n## score_flou.py : {c}\n\n```\n{r.stdout}```\n")
    return "".join(blocs)


def mesurer(manifeste, nom, racine_modeles, sorties_dir=SORTIES,
            predire=None, n=N_DOCUMENTS):
    """`predire` : faux modèle des tests ; sinon le modèle vérifié est chargé."""
    e = entree(manifeste, nom)
    dossier = dossier_modele(racine_modeles, nom)
    taille_mo = None
    if predire is None:
        verifier_fichiers(e, dossier)
        if shutil.which("dart") is None:
            raise Refus("dart introuvable dans le PATH")
        forcer_hors_ligne()
        taille_mo = round(taille_dossier(dossier) / 2**20, 1)
        predire = CHARGEURS[e["famille"]](dossier)
    reglage = os.path.join(sorties_dir, f"graine_{GRAINE_REGLAGE}")
    mesure = os.path.join(sorties_dir, f"graine_{GRAINE_MESURE}")
    preparer_corpus(reglage, GRAINE_REGLAGE, n)
    seuil, seuil_admis = choisir_seuil(
        predire_corpus(predire, reglage)[0], reglage, nom)
    preparer_corpus(mesure, GRAINE_MESURE, n)
    sorties, durees = predire_corpus(predire, mesure)
    ecrire_predictions(sorties, seuil, mesure, nom)
    types = (fuites_par_type(predire, seuil,
                             os.path.join(sorties_dir, "types"))
             if n == N_DOCUMENTS else None)
    verdict = verdict_et_formes(
        nom, seuil, seuil_admis, mesure, types, taille_mo,
        p95(latences_mille_mots(predire, mesure)))
    texte = rapport(nom, e, seuil, mesure, durees, taille_mo,
                    memoire_mo(), verdict) + detail_scoreur(nom, mesure)
    chemin = os.path.join(sorties_dir, f"rapport_{nom}.md")
    with open(chemin, "w", encoding="utf-8") as f:
        f.write(texte)
    return chemin


def main(argv=None):
    p = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    p.add_argument("--modeles", default=MODELES,
                   help="dossier des modèles, hors du dépôt")
    sp = p.add_subparsers(dest="cmd", required=True)
    t = sp.add_parser("telecharger")
    t.add_argument("modele")
    t.add_argument("--relever", action="store_true",
                   help="écrire révision et SHA-256 dans modeles.json")
    sp.add_parser("mesurer").add_argument("modele")
    a = p.parse_args(argv)
    try:
        manifeste = lire_manifeste()
        if a.cmd == "mesurer":
            print("Rapport :", mesurer(manifeste, a.modele, a.modeles))
        elif a.relever:
            relever(manifeste, a.modele)
            print("modeles.json mis à jour : à relire avant de télécharger.")
        else:
            print("Modèle vérifié dans",
                  telecharger(manifeste, a.modele, a.modeles))
    except Refus as r:
        print("Refus :", r, file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
