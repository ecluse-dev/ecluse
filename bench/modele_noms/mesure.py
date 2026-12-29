#!/usr/bin/env python3
"""Mesure du modèle local de détection des noms (P2-1604, spec P2-1573, T1).

Aucune ligne de la bibliothèque : ce script dit ce que le modèle ajouterait à
`Ecluse.redact`, noms seuls, sur des corpus synthétiques. Il tourne sur le
poste du mainteneur, hors CI. Voir LISEZMOI.md.

Deux temps, pour que le seuil ne soit jamais choisi sur les textes qui le
jugent : `choisir` (graine de réglage) écrit `seuil.json`, puis `mesurer`
(graine neuve) le relit et ne s'exécute qu'une fois.

Aucun texte de corpus ni valeur trouvée n'est affiché ou écrit : seulement
des comptes, des empreintes et des noms de fichiers.
"""
import argparse
import hashlib
import json
import math
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ICI = Path(__file__).resolve().parent
RACINE = ICI.parent.parent
# Une suite de lettres et de chiffres : « N'Guessan » fait deux mots, chacun
# noté à part.
MOT = re.compile(r"[^\W_]+")


class Refus(Exception):
    """Tout ce qui empêche de mesurer : jamais de repli, jamais de valeur."""


def empreinte(chemin):
    h = hashlib.sha256()
    with open(chemin, "rb") as f:
        for bloc in iter(lambda: f.read(1 << 20), b""):
            h.update(bloc)
    return h.hexdigest()


def verifie(chemin, attendue):
    if not Path(chemin).is_file():
        raise Refus(f"fichier absent : {chemin}")
    lue = empreinte(chemin)
    if lue != attendue:
        raise Refus(f"empreinte différente pour {chemin} : {lue}")


def telecharge(config, dossier):
    """Seul accès au réseau, sur option explicite, à la révision écrite."""
    from huggingface_hub import hf_hub_download

    modele = config["modele"]
    chemins = [f["chemin"] for f in modele["fichiers"].values()]
    for chemin in chemins + [modele["configuration"]]:
        hf_hub_download(modele["depot"], chemin, local_dir=str(dossier),
                        revision=modele["revision"])


def verifie_fichiers(config, dossier):
    """Rend les empreintes, après refus de tout fichier qui diffère.

    `config.json` n'a pas d'empreinte écrite : elle est relevée ici, gardée
    dans `seuil.json`, puis exigée à l'identique par `mesurer`.
    """
    modele = config["modele"]
    lues = {}
    for cle, fichier in modele["fichiers"].items():
        verifie(Path(dossier) / fichier["chemin"], fichier["sha256"])
        lues[cle] = fichier["sha256"]
    conf = Path(dossier) / modele["configuration"]
    if not conf.is_file():
        raise Refus(f"fichier absent : {conf}")
    lues["configuration"] = empreinte(conf)
    return lues


def colonnes_nom(id2label, noms):
    """Colonnes de sortie qui désignent un nom (B-, I- compris)."""
    colonnes = []
    trouvees = set()
    for rang, etiquette in id2label.items():
        nue = re.sub(r"^[BIES]-", "", etiquette)
        if nue in noms:
            colonnes.append(int(rang))
            trouvees.add(nue)
    if trouvees != set(noms):
        manque = ", ".join(sorted(set(noms) - trouvees))
        raise Refus(f"étiquette absente de la configuration : {manque}")
    return sorted(colonnes)


def fenetres(n, taille, recouvrement):
    """Tranches [debut, fin[ qui couvrent les n jetons, sans en perdre."""
    if not 0 <= recouvrement < taille:
        raise Refus("fenêtre et recouvrement incohérents")
    debut = 0
    while n:
        fin = min(debut + taille, n)
        yield debut, fin
        if fin == n:
            return
        debut = fin - recouvrement


def scores_caracteres(texte, modele, taille, recouvrement):
    """Score de « nom » par caractère (points de code) : le plus grand reçu.

    `modele` offre `decoupe(texte) -> (ids, positions)`, `avant`, `apres`
    (jetons spéciaux) et `note(ids) -> [score par jeton]`.
    """
    ids, positions = modele.decoupe(texte)
    scores = [0.0] * len(texte)
    utile = taille - len(modele.avant) - len(modele.apres)
    for debut, fin in fenetres(len(ids), utile, recouvrement):
        notes = modele.note(modele.avant + ids[debut:fin] + modele.apres)
        if len(notes) != fin - debut + len(modele.avant) + len(modele.apres):
            raise Refus("sortie du modèle de longueur incohérente")
        for note, (a, b) in zip(notes[len(modele.avant):], positions[debut:fin]):
            if not math.isfinite(note) or not 0 <= a <= b <= len(texte):
                raise Refus("score ou position hors bornes")
            for i in range(a, b):
                scores[i] = max(scores[i], note)
    return scores


def mots(texte, scores):
    """[(debut, fin, score)] : un mot vaut le plus fort de ses caractères.

    Un mot sans lettre (date, numéro) n'est pas un nom.
    """
    return [(m.start(), m.end(), max(scores[m.start():m.end()]))
            for m in MOT.finditer(texte)
            if any(c.isalpha() for c in m.group())]


def en_points_de_code(texte, spans):
    """Positions UTF-16 rendues par Dart, ramenées aux points de code."""
    carte = {}
    u = 0
    for i, c in enumerate(texte):
        carte[u] = i
        u += 2 if ord(c) > 0xFFFF else 1
    carte[u] = len(texte)
    try:
        return [(carte[a], carte[b]) for _, a, b in spans]
    except KeyError:
        raise Refus("position d'Écluse hors d'une limite de caractère") from None


def couverts(spans):
    return {i for a, b in spans for i in range(a, b)}


def compte(docs, masques, notes, seuil):
    """Union avec Écluse au seuil donné : en clair par type, témoins touchés.

    `seuil=None` : Écluse seule. Seuls les caractères non blancs comptent.
    """
    clair, total, touches = {}, {}, 0
    for doc, ecluse, liste in zip(docs, masques, notes):
        couvert = couverts(ecluse)
        if seuil is not None:
            couvert |= couverts((a, b) for a, b, s in liste if s >= seuil)
        texte = doc["text"]
        for e in doc["entities"]:
            utiles = [i for i in range(e["start"], e["end"])
                      if not texte[i].isspace()]
            total[e["type"]] = total.get(e["type"], 0) + len(utiles)
            clair[e["type"]] = clair.get(e["type"], 0) + sum(
                i not in couvert for i in utiles)
        touches += any(not texte[i].isspace() for i in couvert)
    return {"clair": clair, "total": total, "touches": touches,
            "documents": len(docs)}


def evalue(lots, seuil):
    return {nom: compte(*lot, seuil) for nom, lot in lots.items()}


def admis(resultats, part):
    return all(r["touches"] <= part * r["documents"]
               for nom, r in resultats.items() if "temoin" in nom)


def choisit_seuil(lots, seuils, part):
    """Le moins de caractères de noms en clair parmi les seuils qui touchent
    au plus `part` de chaque témoin ; à égalité, le seuil le plus haut."""
    table = [(s, evalue(lots, s)) for s in seuils]
    bons = [(r["decision"]["clair"].get("nom", 0), -s)
            for s, r in table if admis(r, part)]
    if not bons:
        raise Refus("aucun seuil ne tient la limite sur les témoins")
    return -min(bons)[1], table


def genere_corpus(graine, n, dossier):
    """Corpus de décision (P2-892) et son témoin, témoin flou."""
    for script in ("generate_corpus_decision_ner.py", "generate_corpus_flou.py"):
        subprocess.run(
            [sys.executable, str(RACINE / "bench" / script), "--n", str(n),
             "--seed", str(graine), "--out-dir", str(dossier)],
            check=True, stdout=subprocess.DEVNULL)
    return {
        "decision": Path(dossier) / f"corpus_decision_{graine}.jsonl",
        "temoin": Path(dossier) / f"corpus_decision_temoin_{graine}.jsonl",
        "temoin_flou": Path(dossier) / "corpus_flou_temoin.jsonl",
    }


def spans_ecluse(corpus, sortie):
    """Ce que `Ecluse.redact` masque, sans option (bench/run_spans.dart)."""
    dart = shutil.which("dart")
    if dart is None:
        raise Refus("`dart` introuvable dans le PATH")
    subprocess.run(
        [dart, "--packages=.dart_tool/package_config.json",
         "bench/run_spans.dart", str(corpus), str(sortie)],
        cwd=RACINE, check=True)
    lignes = Path(sortie).read_text(encoding="utf-8").splitlines()
    return [json.loads(ligne)["defaut"] for ligne in lignes]


def prepare(config, modele, graine, spans, dossier):
    """{lot: (documents, masques d'Écluse, notes du modèle)}, et empreintes."""
    lots, sommes = {}, {}
    fen = config["fenetre"]
    corpus = genere_corpus(graine, config["documents"], dossier)
    for nom, chemin in corpus.items():
        docs = [json.loads(ligne) for ligne in
                chemin.read_text(encoding="utf-8").split("\n") if ligne]
        bruts = spans(chemin, Path(dossier) / f"spans_{nom}.jsonl")
        if len(bruts) != len(docs):
            raise Refus("Écluse n'a pas rendu un résultat par document")
        masques = [en_points_de_code(d["text"], s) for d, s in zip(docs, bruts)]
        notes = [mots(d["text"], scores_caracteres(
            d["text"], modele, fen["jetons"], fen["recouvrement"]))
            for d in docs]
        lots[nom] = (docs, masques, notes)
        sommes[nom] = empreinte(chemin)
    return lots, sommes


def protocole(config, fichiers):
    """Ce qui ne doit pas changer entre le choix du seuil et la mesure."""
    return {"fichiers": fichiers, "fenetre": config["fenetre"],
            "etiquettes_nom": config["modele"]["etiquettes_nom"],
            "mesure_py": empreinte(Path(__file__))}


def ecrit(chemin, donnees):
    Path(chemin).write_text(
        json.dumps(donnees, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8")


def choisir(config, fichiers, modele, sorties, spans=spans_ecluse):
    with tempfile.TemporaryDirectory() as tmp:
        lots, sommes = prepare(
            config, modele, config["graine_reglage"], spans, tmp)
    seuil, table = choisit_seuil(
        lots, config["seuils"], config["temoin_touche_max"])
    ecrit(Path(sorties) / "seuil.json", {
        "seuil": seuil,
        "graine": config["graine_reglage"],
        "protocole": protocole(config, fichiers),
        "corpus_sha256": sommes,
        "ecluse_seule": evalue(lots, None),
        "par_seuil": [{"seuil": s, "resultats": r} for s, r in table],
    })
    return seuil


def mesurer(config, fichiers, modele, sorties, spans=spans_ecluse):
    fiche, resultat = Path(sorties) / "seuil.json", Path(sorties) / "mesure.json"
    if not fiche.is_file():
        raise Refus("pas de seuil.json : lancer `choisir` d'abord")
    if resultat.exists():
        raise Refus(f"mesure déjà faite : {resultat}")
    choix = json.loads(fiche.read_text(encoding="utf-8"))
    if choix["protocole"] != protocole(config, fichiers):
        raise Refus("fichiers, fenêtres ou script changés depuis `choisir`")
    if config["graine_mesure"] == choix["graine"]:
        raise Refus("la graine de mesure est celle du réglage")
    with tempfile.TemporaryDirectory() as tmp:
        lots, sommes = prepare(
            config, modele, config["graine_mesure"], spans, tmp)
    seule, avec = evalue(lots, None), evalue(lots, choix["seuil"])
    avant = seule["decision"]["clair"].get("nom", 0)
    apres = avec["decision"]["clair"].get("nom", 0)
    donnees = {
        "seuil": choix["seuil"],
        "graine": config["graine_mesure"],
        "corpus_sha256": sommes,
        "ecluse_seule": seule,
        "union": avec,
        "noms_en_clair": {"ecluse_seule": avant, "union": apres},
        "gain_de_moitie": 2 * apres <= avant,
        "temoins_tenus": admis(avec, config["temoin_touche_max"]),
    }
    ecrit(resultat, donnees)
    return donnees


class ModeleOnnx:
    """Le vrai modèle. Importé seulement ici : la CI n'a pas ces paquets."""

    def __init__(self, config, dossier):
        import numpy
        import onnxruntime
        from tokenizers import Tokenizer

        # Les binaires Windows envoient sinon des évènements d'usage.
        onnxruntime.disable_telemetry_events()
        modele = config["modele"]
        fichiers = modele["fichiers"]
        self._np = numpy
        self._tok = Tokenizer.from_file(
            str(Path(dossier) / fichiers["decoupage"]["chemin"]))
        self._tok.no_truncation()
        self._tok.no_padding()
        essai = self._tok.encode("a")
        speciaux = essai.special_tokens_mask
        nus = [i for i, s in enumerate(speciaux) if not s]
        if not nus:
            raise Refus("découpage incompréhensible")
        self.avant = essai.ids[:nus[0]]
        self.apres = essai.ids[nus[-1] + 1:]
        conf = json.loads((Path(dossier) / modele["configuration"])
                          .read_text(encoding="utf-8"))
        self._etiquettes = len(conf["id2label"])
        self._colonnes = colonnes_nom(conf["id2label"], modele["etiquettes_nom"])
        self._session = onnxruntime.InferenceSession(
            str(Path(dossier) / fichiers["modele"]["chemin"]),
            providers=["CPUExecutionProvider"])
        self._entrees = [e.name for e in self._session.get_inputs()]
        inconnues = set(self._entrees) - {
            "input_ids", "attention_mask", "token_type_ids"}
        if inconnues:
            raise Refus(f"entrée de modèle inconnue : {sorted(inconnues)}")

    def decoupe(self, texte):
        e = self._tok.encode(texte, add_special_tokens=False)
        return e.ids, e.offsets

    def note(self, ids):
        """Probabilité (softmax) que le jeton soit un nom, B- et I- sommés."""
        np = self._np
        entree = np.array([ids], dtype=np.int64)
        valeurs = {"input_ids": entree, "attention_mask": np.ones_like(entree),
                   "token_type_ids": np.zeros_like(entree)}
        sortie = self._session.run(
            None, {n: valeurs[n] for n in self._entrees})[0]
        if sortie.shape != (1, len(ids), self._etiquettes):
            raise Refus("forme de sortie du modèle inattendue")
        logits = sortie[0].astype(np.float64)
        probas = np.exp(logits - logits.max(axis=1, keepdims=True))
        probas /= probas.sum(axis=1, keepdims=True)
        return probas[:, self._colonnes].sum(axis=1).tolist()


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("etape", choices=["choisir", "mesurer"])
    ap.add_argument("--dossier", required=True,
                    help="dossier du modèle, hors du dépôt")
    ap.add_argument("--telecharger", action="store_true",
                    help="télécharger la révision écrite dans modeles.json")
    ap.add_argument("--config", default=str(ICI / "modeles.json"))
    ap.add_argument("--sorties", default=str(ICI))
    args = ap.parse_args(argv)
    try:
        config = json.loads(Path(args.config).read_text(encoding="utf-8"))
        if args.telecharger:
            telecharge(config, args.dossier)
        fichiers = verifie_fichiers(config, args.dossier)
        modele = ModeleOnnx(config, args.dossier)
        if args.etape == "choisir":
            seuil = choisir(config, fichiers, modele, args.sorties)
            print(f"seuil retenu : {seuil} (voir seuil.json)")
        else:
            r = mesurer(config, fichiers, modele, args.sorties)
            clair = r["noms_en_clair"]
            print(f"noms en clair : {clair['ecluse_seule']} -> {clair['union']}"
                  f" ; gain de moitié : {r['gain_de_moitie']}"
                  f" ; témoins tenus : {r['temoins_tenus']}")
    except Refus as refus:
        print(f"refus : {refus}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
