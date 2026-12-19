#!/usr/bin/env python3
"""Banc de mesure de la dictée vocale (P2-778, décision 197).

À lancer **sur le poste du mainteneur** : aucune session d'agent ne télécharge
de modèle ni ne transcrit de son. Le banc prend des fichiers son synthétiques
déposés à la main, les transcrit avec whisper.cpp et chacun des modèles
candidats (Whisper large-v3-turbo, Parakeet v3), passe le texte transcrit à
`Ecluse.redact` (chemin du produit : c'est ce que recevrait le LLM) et compte
les noms et les identifiants qui restent en clair. Il rend un tableau par
modèle, avec les seuils GO/STOP de la décision 197 (D6).

Entrées
-------
  --sons DOSSIER      contient `manifeste.jsonl` et les fichiers WAV
                      (16 kHz, mono, 16 bits : le format de whisper.cpp)
  --modeles FICHIER   JSON : [{"nom": ..., "chemin": ..., "sha256": ...,
                      "arguments": [...]}] ; `arguments` est facultatif
                      (défaut : -l fr -nt -np) ; les options de Parakeet sont à
                      vérifier à la main dans la version de whisper.cpp utilisée
  --moteur CHEMIN     exécutable `whisper-cli` (compilé localement, 1.9.4 ou
                      plus ; la version n'est pas vérifiée par le banc, son
                      SHA-256 est affiché pour être consigné)
  --moteur-sha256 H   facultatif : refuse un moteur d'empreinte différente

Une ligne du manifeste (voix de synthèse, aucune donnée réelle, règle 1) :

  {"id": "d001", "audio": "d001.wav", "noms": ["Marie Benali"],
   "identifiants": [{"type": "nir", "dicte": "2 84 05 75 ..."}]}

`dicte` est le texte tel qu'il a été prononcé (chiffres ou mots-nombres).

Garanties
---------
- Empreinte SHA-256 du modèle vérifiée **avant** toute transcription ; une
  empreinte différente, un fichier absent ou une empreinte qui n'a pas 64
  caractères hexadécimaux (pas de MD5 ni de SHA-1) arrête le banc, motif fixe.
- Aucune connexion réseau ouverte par ce script : les appels `socket` de
  Python sont bloqués au démarrage (un test le prouve) et le module n'importe
  aucune bibliothèque réseau. Les programmes lancés (whisper-cli, dart) sont
  des processus à part, que ce blocage ne couvre pas : à lancer sans réseau
  (Linux : `unshare -rn`) pour une preuve complète.
- Refus explicite (règle 4) : manifeste ou audio illisible, texte transcrit
  vide, masquage en échec -> STOP ou arrêt avec un motif, jamais « rien à
  masquer ». Aucun texte transcrit, nom ou identifiant n'est affiché : seuls
  des compteurs et des identifiants de documents sortent.

Définitions (ce que le banc compte)
-----------------------------------
- Un nom est « laissé en clair » si un de ses mots (accents et casse
  ignorés, 3 lettres ou plus, hors particules) subsiste hors des zones
  masquées, tel quel ou presque (ressemblance d'au moins 0,8 pour les mots de
  4 lettres ou plus : un nom mal transcrit mais reconnaissable compte).
- Un identifiant est « laissé en clair » si 4 mots ou chiffres consécutifs de
  sa dictée subsistent hors des zones masquées (les chiffres sont éclatés un
  à un et les mots de un à neuf ramenés à des chiffres).
- Seuils (D6) : GO si moins de 1 % des noms et aucun identifiant sont
  laissés en clair, aucun document illisible. Durée par minute de son et
  mémoire sont rapportées, sans seuil. Moins de 100 noms : le seuil de 1 %
  n'a pas de sens, le tableau l'écrit.
"""

import argparse
import difflib
import hashlib
import json
import os
import re
import socket
import subprocess
import sys
import tempfile
import time
import unicodedata
import wave
from dataclasses import dataclass

SEUIL_NOMS = 0.01          # D6 : strictement moins de 1 % de noms en clair
SEUIL_IDENTIFIANTS = 0     # D6 : aucun identifiant en clair
ECHANTILLON_MIN_NOMS = 100
RUN_IDENTIFIANT = 4
RESSEMBLANCE_NOM = 0.8
ARGUMENTS_DEFAUT = ["-l", "fr", "-nt", "-np"]
FORMAT_WAV = (1, 2, 16000)  # canaux, octets par échantillon, fréquence

PARTICULES = {"des", "van", "von", "der", "den", "dit", "les"}
CHIFFRES = {"zero": "0", "un": "1", "une": "1", "deux": "2", "trois": "3",
            "quatre": "4", "cinq": "5", "six": "6", "sept": "7", "huit": "8",
            "neuf": "9"}

MOTIFS = {
    "moteur_absent": "moteur de transcription introuvable",
    "moteur_non_conforme": "empreinte SHA-256 du moteur différente de celle attendue",
    "modele_absent": "fichier du modèle introuvable",
    "modele_non_conforme": "empreinte SHA-256 du modèle différente de celle attendue",
    "empreinte_invalide": "empreinte attendue absente ou autre qu'un SHA-256 de 64 caractères hexadécimaux",
    "modeles_invalides": "liste des modèles illisible ou incomplète",
    "manifeste_invalide": "manifeste illisible ou incomplet",
    "audio_absent": "fichier son du manifeste introuvable",
    "audio_non_pris_en_charge": "son autre que WAV 16 kHz mono 16 bits, ou vide",
    "transcription_echouee": "le moteur de transcription a échoué",
    "masquage_echoue": "Ecluse.redact n'a pas pu traiter les textes transcrits",
}


class Refus(Exception):
    """Arrêt du banc : un motif fixe, jamais une valeur tirée d'un texte."""

    def __init__(self, code):
        super().__init__(f"{code} : {MOTIFS[code]}")
        self.code = code


# --- réseau -----------------------------------------------------------------

_ORIGINAUX = {}


def bloquer_reseau():
    """Rend impossible toute connexion ouverte depuis ce processus Python."""

    def interdit(*_a, **_k):
        raise RuntimeError("réseau interdit au banc de dictée")

    for nom in ("create_connection", "getaddrinfo", "gethostbyname"):
        _ORIGINAUX.setdefault(nom, getattr(socket, nom))
        setattr(socket, nom, interdit)
    for nom in ("connect", "connect_ex"):
        _ORIGINAUX.setdefault("socket." + nom, getattr(socket.socket, nom))
        setattr(socket.socket, nom, interdit)


def debloquer_reseau():
    """Pour les tests seulement : remet les fonctions d'origine."""
    for nom, f in list(_ORIGINAUX.items()):
        if nom.startswith("socket."):
            setattr(socket.socket, nom[7:], f)
        else:
            setattr(socket, nom, f)
    _ORIGINAUX.clear()


# --- empreintes et entrées ----------------------------------------------------

def sha256_fichier(chemin):
    h = hashlib.sha256()
    with open(chemin, "rb") as f:
        for bloc in iter(lambda: f.read(1 << 20), b""):
            h.update(bloc)
    return h.hexdigest()


def _empreinte_valide(valeur):
    return isinstance(valeur, str) and re.fullmatch(r"[0-9a-fA-F]{64}", valeur) is not None


def verifier_fichier(chemin, attendu, absent, non_conforme):
    if not _empreinte_valide(attendu):
        raise Refus("empreinte_invalide")
    if not os.path.isfile(chemin):
        raise Refus(absent)
    if sha256_fichier(chemin) != attendu.lower():
        raise Refus(non_conforme)


def charger_modeles(chemin_json):
    try:
        with open(chemin_json, encoding="utf-8") as f:
            liste = json.load(f)
        if not isinstance(liste, list) or not liste:
            raise ValueError
        modeles = []
        for m in liste:
            args = m.get("arguments", ARGUMENTS_DEFAUT)
            if not (isinstance(m["nom"], str) and isinstance(m["chemin"], str)
                    and isinstance(args, list)):
                raise ValueError
            modeles.append({"nom": m["nom"], "chemin": m["chemin"],
                            "sha256": m.get("sha256"), "arguments": [str(a) for a in args]})
    except (OSError, ValueError, KeyError, TypeError, AttributeError):
        raise Refus("modeles_invalides") from None
    if len({m["nom"] for m in modeles}) != len(modeles):
        raise Refus("modeles_invalides")
    return modeles


def duree_wav(chemin):
    """Durée en secondes ; refuse tout ce qui n'est pas du WAV 16 kHz mono 16 bits."""
    try:
        with wave.open(chemin, "rb") as w:
            if (w.getnchannels(), w.getsampwidth(), w.getframerate()) != FORMAT_WAV:
                raise Refus("audio_non_pris_en_charge")
            secondes = w.getnframes() / w.getframerate()
    except (wave.Error, EOFError):
        raise Refus("audio_non_pris_en_charge") from None
    if secondes <= 0:
        raise Refus("audio_non_pris_en_charge")
    return secondes


def charger_manifeste(dossier):
    """Liste de documents {id, audio (chemin), duree, noms, identifiants}."""
    chemin = os.path.join(dossier, "manifeste.jsonl")
    docs = []
    try:
        with open(chemin, encoding="utf-8") as f:
            for ligne in f:
                if not ligne.strip():
                    continue
                d = json.loads(ligne)
                noms, ids = d.get("noms", []), d.get("identifiants", [])
                if not (isinstance(d["id"], str) and isinstance(d["audio"], str)
                        and isinstance(noms, list) and isinstance(ids, list)
                        and all(isinstance(n, str) and n.strip() for n in noms)
                        and all(isinstance(i["type"], str) and isinstance(i["dicte"], str)
                                and i["dicte"].strip() for i in ids)):
                    raise ValueError
                docs.append({"id": d["id"], "audio": os.path.join(dossier, d["audio"]),
                             "noms": noms, "identifiants": ids})
    except (OSError, ValueError, KeyError, TypeError, AttributeError):
        raise Refus("manifeste_invalide") from None
    if not docs or len({d["id"] for d in docs}) != len(docs):
        raise Refus("manifeste_invalide")
    if not any(d["noms"] or d["identifiants"] for d in docs):
        raise Refus("manifeste_invalide")  # rien à mesurer : pas de GO possible
    for d in docs:
        if not os.path.isfile(d["audio"]):
            raise Refus("audio_absent")
        d["duree"] = duree_wav(d["audio"])
    return docs


# --- transcription ------------------------------------------------------------

@dataclass
class Transcription:
    texte: str
    secondes: float
    memoire_ko: "int | None"  # None : non mesurée


def _pic_memoire_windows(proc):
    try:
        import ctypes
        from ctypes import wintypes

        class Compteurs(ctypes.Structure):
            _fields_ = [("cb", wintypes.DWORD), ("PageFaultCount", wintypes.DWORD)] + [
                (n, ctypes.c_size_t) for n in (
                    "PeakWorkingSetSize", "WorkingSetSize", "QuotaPeakPagedPoolUsage",
                    "QuotaPagedPoolUsage", "QuotaPeakNonPagedPoolUsage",
                    "QuotaNonPagedPoolUsage", "PagefileUsage", "PeakPagefileUsage")]

        c = Compteurs()
        c.cb = ctypes.sizeof(c)
        ok = ctypes.windll.psapi.GetProcessMemoryInfo(
            wintypes.HANDLE(int(proc._handle)), ctypes.byref(c), c.cb)
        return c.PeakWorkingSetSize // 1024 if ok else None
    except Exception:  # noqa: BLE001 - mesure facultative, signalée « non mesurée »
        return None


class WhisperCpp:
    """Transcrit avec `whisper-cli` ; mesure durée et pic de mémoire du processus."""

    def __init__(self, moteur):
        self.moteur = moteur

    def transcrire(self, audio, modele):
        cmd = [self.moteur, "-m", modele["chemin"], "-f", audio] + modele["arguments"]
        with tempfile.TemporaryFile() as sortie, tempfile.TemporaryFile() as erreur:
            debut = time.monotonic()
            try:
                proc = subprocess.Popen(cmd, stdout=sortie, stderr=erreur,
                                        stdin=subprocess.DEVNULL)
            except OSError:
                raise Refus("moteur_absent") from None
            if hasattr(os, "wait4"):  # Linux, macOS : pic propre à ce processus
                _, statut, ru = os.wait4(proc.pid, 0)
                proc.returncode = os.waitstatus_to_exitcode(statut)
                memoire = ru.ru_maxrss // (1024 if sys.platform == "darwin" else 1)
            else:  # Windows
                proc.wait()
                memoire = _pic_memoire_windows(proc)
            secondes = time.monotonic() - debut
            if proc.returncode != 0:
                raise Refus("transcription_echouee")
            sortie.seek(0)
            texte = sortie.read().decode("utf-8", errors="replace")
        return Transcription(" ".join(texte.split()), secondes, memoire)


# --- masquage -------------------------------------------------------------------

class DartRedacteur:
    """`Ecluse.redact` via `bin/run_redact_bench.dart` (chemin du produit).

    Retourne, par identifiant de document, la liste des (début, fin) masqués.
    Les textes passent par un dossier temporaire supprimé ensuite ; ni la
    sortie ni les erreurs de Dart ne sont affichées.
    """

    def __init__(self, racine):
        self.paquet = os.path.join(racine, "packages", "ecluse_redact")

    def masquer(self, textes):
        with tempfile.TemporaryDirectory() as tmp:
            corpus, pred = os.path.join(tmp, "c.jsonl"), os.path.join(tmp, "p.jsonl")
            with open(corpus, "w", encoding="utf-8") as f:
                for i, t in textes.items():
                    f.write(json.dumps({"id": i, "text": t, "entities": []},
                                       ensure_ascii=False) + "\n")
            try:
                r = subprocess.run(["dart", "run", "bin/run_redact_bench.dart", corpus, pred],
                                   cwd=self.paquet, stdin=subprocess.DEVNULL,
                                   capture_output=True)
                if r.returncode != 0:
                    raise Refus("masquage_echoue")
                with open(pred, encoding="utf-8") as f:
                    sortie = {}
                    for ligne in f:
                        d = json.loads(ligne)
                        sortie[d["id"]] = [(e["start"], e["end"]) for e in d["entities"]]
            except (OSError, ValueError, KeyError, TypeError):
                raise Refus("masquage_echoue") from None
        if set(sortie) != set(textes):
            raise Refus("masquage_echoue")
        return sortie


# --- comptage -------------------------------------------------------------------

def normaliser(s):
    s = unicodedata.normalize("NFD", s.lower())
    return "".join(c for c in s if unicodedata.category(c) != "Mn")


def mots_nom(nom):
    return [m for m in re.findall(r"[a-z]+", normaliser(nom))
            if len(m) >= 3 and m not in PARTICULES]


def jetons_identifiant(texte):
    jetons = []
    for m in re.findall(r"[a-z]+|\d", normaliser(texte)):
        jetons.append(CHIFFRES.get(m, m))
    return jetons


def restes(texte, zones):
    """Segments du texte hors des zones masquées (on ne saute pas un masque)."""
    segments, pos = [], 0
    for debut, fin in sorted(zones):
        if debut > pos:
            segments.append(texte[pos:debut])
        pos = max(pos, fin)
    if pos < len(texte):
        segments.append(texte[pos:])
    return segments


def nom_en_clair(nom, segments):
    """Renvoie (en_clair, exact)."""
    visibles = [m for s in segments for m in re.findall(r"[a-z]+", normaliser(s))]
    approchant = False
    for mot in mots_nom(nom):
        for v in visibles:
            if v == mot:
                return True, True
            if (len(mot) >= 4 and len(v) >= 4 and
                    difflib.SequenceMatcher(None, mot, v).ratio() >= RESSEMBLANCE_NOM):
                approchant = True
    return approchant, False


def identifiant_en_clair(dicte, segments):
    ref = jetons_identifiant(dicte)
    k = min(RUN_IDENTIFIANT, len(ref))
    if k == 0:
        return False
    runs = {tuple(ref[i:i + k]) for i in range(len(ref) - k + 1)}
    for s in segments:
        j = jetons_identifiant(s)
        if any(tuple(j[i:i + k]) in runs for i in range(len(j) - k + 1)):
            return True
    return False


def mesurer_modele(modele, docs, transcripteur, redacteur):
    """Résultat d'un modèle : compteurs, jamais de texte."""
    textes, mesures = {}, {}
    for d in docs:
        t = transcripteur.transcrire(d["audio"], modele)
        mesures[d["id"]] = t
        textes[d["id"]] = t.texte
    vides = sorted(i for i, t in textes.items() if not t.strip())
    masques = redacteur.masquer(textes) if textes else {}
    r = {"nom": modele["nom"], "documents": len(docs), "vides": vides,
         "noms": 0, "noms_en_clair": 0, "noms_approchants": 0, "docs_noms": [],
         "identifiants": 0, "identifiants_en_clair": 0, "docs_identifiants": [],
         "par_type": {}}
    for d in docs:
        segs = restes(textes[d["id"]], masques[d["id"]])
        for nom in d["noms"]:
            r["noms"] += 1
            clair, exact = nom_en_clair(nom, segs)
            if clair:
                r["noms_en_clair"] += 1
                r["noms_approchants"] += not exact
                r["docs_noms"].append(d["id"])
        for ident in d["identifiants"]:
            t = r["par_type"].setdefault(ident["type"], [0, 0])
            t[1] += 1
            r["identifiants"] += 1
            if identifiant_en_clair(ident["dicte"], segs):
                t[0] += 1
                r["identifiants_en_clair"] += 1
                r["docs_identifiants"].append(d["id"])
    minutes = sum(d["duree"] for d in docs) / 60
    r["secondes_par_minute"] = sum(m.secondes for m in mesures.values()) / minutes
    pics = [m.memoire_ko for m in mesures.values()]
    r["memoire_mo"] = None if any(p is None for p in pics) else max(pics) / 1024
    # Aucun nom au manifeste : le seuil sur les noms n'est pas mesuré (None).
    r["verdict_noms"] = (r["noms_en_clair"] / r["noms"] < SEUIL_NOMS) if r["noms"] else None
    r["verdict_identifiants"] = r["identifiants_en_clair"] <= SEUIL_IDENTIFIANTS
    r["verdict"] = ("GO" if r["verdict_noms"] is not False and r["verdict_identifiants"]
                    and not vides else "STOP")
    return r


def tableau(r):
    def part(a, b):
        return f"{a} / {b}" + (f" = {100 * a / b:.2f} %" if b else "")

    lignes = [f"## {r['nom']}",
              f"- documents transcrits : {r['documents']}, textes vides : {len(r['vides'])}"
              + (f" ({', '.join(r['vides'])})" if r["vides"] else "")]
    lignes.append(f"- noms laissés en clair : {part(r['noms_en_clair'], r['noms'])}"
                  f" (dont {r['noms_approchants']} mal transcrits mais reconnaissables)"
                  f" ; seuil : moins de 1 % -> "
                  f"{'non mesuré' if r['verdict_noms'] is None else ('ok' if r['verdict_noms'] else 'dépassé')}")
    if 0 < r["noms"] < ECHANTILLON_MIN_NOMS:
        lignes.append(f"  attention : {r['noms']} noms seulement, le seuil de 1 % "
                      f"n'a pas de sens sous {ECHANTILLON_MIN_NOMS}")
    lignes.append(f"- identifiants laissés en clair : {part(r['identifiants_en_clair'], r['identifiants'])}"
                  f" ; seuil : aucun -> {'ok' if r['verdict_identifiants'] else 'dépassé'}")
    for t, (a, b) in sorted(r["par_type"].items()):
        lignes.append(f"  - {t} : {a} / {b}")
    lignes.append(f"- durée de calcul : {r['secondes_par_minute']:.1f} s par minute de son (rapportée)")
    lignes.append("- mémoire, pic du moteur : " + (
        f"{r['memoire_mo']:.0f} Mo (rapportée)" if r["memoire_mo"] is not None
        else "non mesurée sur cette plateforme"))
    if r["docs_noms"] or r["docs_identifiants"]:
        lignes.append("- documents avec une fuite (identifiants de documents) : "
                      + ", ".join(sorted(set(r["docs_noms"] + r["docs_identifiants"]))))
    lignes.append(f"- verdict : **{r['verdict']}**")
    return "\n".join(lignes)


def lancer(args, transcripteur=None, redacteur=None):
    """Retourne le code de sortie : 0 GO pour tous, 1 STOP pour un modèle au moins."""
    modeles = charger_modeles(args.modeles)
    for m in modeles:
        verifier_fichier(m["chemin"], m["sha256"], "modele_absent", "modele_non_conforme")
    if transcripteur is None:
        if not os.path.isfile(args.moteur):
            raise Refus("moteur_absent")
        if args.moteur_sha256:
            verifier_fichier(args.moteur, args.moteur_sha256, "moteur_absent", "moteur_non_conforme")
        transcripteur = WhisperCpp(args.moteur)
    docs = charger_manifeste(args.sons)
    redacteur = redacteur or DartRedacteur(args.racine)
    print("# Banc de dictée (P2-778) : texte transcrit puis `Ecluse.redact`")
    if transcripteur.__class__ is WhisperCpp:
        print(f"moteur : {os.path.basename(args.moteur)}, SHA-256 {sha256_fichier(args.moteur)}")
    resultats = [mesurer_modele(m, docs, transcripteur, redacteur) for m in modeles]
    for r, m in zip(resultats, modeles):
        print()
        print(tableau(r))
        print(f"  empreinte du modèle vérifiée : {m['sha256'].lower()}")
    return 0 if all(r["verdict"] == "GO" for r in resultats) else 1


def main(argv=None):
    p = argparse.ArgumentParser(description="Banc de mesure de la dictée (P2-778).")
    p.add_argument("--sons", required=True, help="dossier : manifeste.jsonl et fichiers WAV")
    p.add_argument("--modeles", required=True, help="JSON : nom, chemin, sha256 de chaque modèle")
    p.add_argument("--moteur", required=True, help="exécutable whisper-cli")
    p.add_argument("--moteur-sha256", help="empreinte attendue du moteur")
    p.add_argument("--racine", default=os.getcwd(), help="racine du dépôt (défaut : dossier courant)")
    args = p.parse_args(argv)
    bloquer_reseau()
    try:
        return lancer(args)
    except Refus as e:
        print(f"REFUS {e}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main())
