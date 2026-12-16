"""Outil P2-656 : protocole de la spec P2-399 § 5 prêt à exécuter.

Question mesurée : un LLM recopie-t-il fidèlement un jeton à variante
`[NOM_1.2]`, et la restauration donne-t-elle le bon texte ? Trois conditions
(§ 5) : (a) consigne seule ; (b) consigne + phrase du § 4.4 point 2 ;
(c) témoin, où chaque variante porte un numéro distinct (`[NOM_2]`).

Sous-commandes, enchaînées par `protocole_variantes_llm.sh` :
- `selection` : 72 documents « écritures différentes » et 36 « deux personnes,
  même patronyme », tirés par graine fixe dans le corpus synthétique ;
- `appels` : envoie chaque texte masqué au LLM choisi par `ECLUSE_BANC_LLM` ;
- `score` : tableau exacte / signalée / fausse par condition.

Ce module est le **seul** endroit du banc qui appelle un réseau, et seulement
quand `ECLUSE_BANC_LLM` désigne un fournisseur réel : c'est l'outil que le
mainteneur lance sur son poste (P2-636). `simule` et `simule-point` répondent
localement, sans réseau : ce sont eux que les tests utilisent. Seule la
bibliothèque standard est utilisée (aucune dépendance nouvelle).

Les clés ne sont lues que dans l'environnement, jamais écrites ; les messages
d'erreur ne reprennent ni la clé, ni le corps de la réponse, ni le texte.
"""

import argparse
import json
import os
import random
import re
import sys
import urllib.error
import urllib.request
from urllib.parse import urlparse

CONSIGNE = ("Réécris ce paragraphe en une phrase, en gardant les étiquettes "
            "entre crochets exactement comme elles sont écrites.")
# Phrase du § 4.4 point 2 de la spec, telle que la démo l'envoie.
PHRASE_VARIANTE = ("Un identifiant tel que [NOM_1.2] désigne la même personne "
                   "que [NOM_1], écrite autrement : recopie-le tel quel, point "
                   "compris.")
CONDITIONS = ("a", "b", "c")
TAILLE_MAX_REPONSE = 4 << 20
DELAI_S = 60

FOURNISSEURS = {
    # nom : (variable de clé, URL par défaut)
    "anthropic": ("ANTHROPIC_API_KEY", "https://api.anthropic.com/v1"),
    "openai": ("OPENAI_API_KEY", "https://api.openai.com/v1"),
    "gemini": ("GEMINI_API_KEY",
               "https://generativelanguage.googleapis.com/v1beta"),
    "ollama": (None, "http://localhost:11434/v1"),
}
SIMULES = ("simule", "simule-point")


class ErreurBanc(Exception):
    """Refus explicite : le banc s'arrête plutôt que de compter sur des
    données partielles. Message fixe, sans valeur ni clé."""


# --- Sélection -------------------------------------------------------------

def selection(documents, graine=42):
    """72 « écritures différentes » + 36 « deux personnes, même patronyme »,
    tirés par graine fixe, dans l'ordre des identifiants."""
    rng = random.Random(graine)
    choisis = []
    for famille, n in (("ecritures_differentes", 72),
                       ("deux_personnes_meme_nom", 36)):
        pool = sorted((d for d in documents if d.get("famille") == famille),
                      key=lambda d: d["id"])
        if len(pool) < n:
            raise ErreurBanc(f"corpus trop petit pour la famille {famille}")
        choisis += rng.sample(pool, n)
    return sorted(choisis, key=lambda d: d["id"])


# --- Appels ----------------------------------------------------------------

def prompt(condition, masque):
    consigne = CONSIGNE if condition != "b" else f"{CONSIGNE} {PHRASE_VARIANTE}"
    return f"{consigne}\n\n{masque}"


def _repond_simule(mode, texte):
    """LLM simulé : recopie le texte masqué ; `simule-point` supprime en plus
    le point des variantes (`[NOM_1.2]` → `[NOM_12]`)."""
    masque = texte.split("\n\n", 1)[1]
    if mode == "simule-point":
        return re.sub(r"\[([A-Z_]+_[0-9]+)\.([0-9]+)\]", r"[\1\2]", masque)
    return masque


class _SansRedirection(urllib.request.HTTPRedirectHandler):
    # Une redirection recopierait l'en-tête de clé vers une autre adresse :
    # jamais suivie, elle devient une erreur HTTP.
    def redirect_request(self, *args, **kwargs):
        return None


def _http_post(url, entetes, corps):
    """POST JSON borné ; renvoie l'objet décodé ou lève ErreurBanc."""
    requete = urllib.request.Request(
        url, data=json.dumps(corps).encode("utf-8"), method="POST",
        headers={"content-type": "application/json", **entetes})
    ouvreur = urllib.request.build_opener(_SansRedirection)
    try:
        with ouvreur.open(requete, timeout=DELAI_S) as reponse:
            brut = reponse.read(TAILLE_MAX_REPONSE + 1)
    except urllib.error.HTTPError as e:
        raise ErreurBanc(f"le fournisseur a renvoyé une erreur (HTTP {e.code})") \
            from None
    except Exception:  # noqa: BLE001 — le texte de l'erreur peut citer l'URL
        raise ErreurBanc("fournisseur injoignable (réseau, délai ou adresse)") \
            from None
    if len(brut) > TAILLE_MAX_REPONSE:
        raise ErreurBanc("réponse du fournisseur trop volumineuse")
    try:
        return json.loads(brut.decode("utf-8"))
    except (UnicodeDecodeError, ValueError):
        raise ErreurBanc("réponse du fournisseur illisible") from None


def _verifie_url(fournisseur, url, cle):
    u = urlparse(url)
    local = u.hostname in ("localhost", "127.0.0.1", "::1")
    if u.scheme not in ("http", "https") or not u.hostname or u.username:
        raise ErreurBanc("ECLUSE_BANC_URL invalide (http ou https, sans "
                         "identifiant)")
    if cle and u.scheme != "https" and not local:
        raise ErreurBanc("une clé ne part qu'en HTTPS hors de cette machine")


def configuration(env):
    """Lit le choix du LLM dans l'environnement ; ErreurBanc si incomplet."""
    nom = env.get("ECLUSE_BANC_LLM", "")
    temperature = env.get("ECLUSE_BANC_TEMPERATURE")
    if temperature is not None:
        try:
            temperature = float(temperature)
        except ValueError:
            raise ErreurBanc("ECLUSE_BANC_TEMPERATURE illisible") from None
    if nom in SIMULES:
        return {"llm": nom, "modele": nom, "temperature": temperature}
    if nom not in FOURNISSEURS:
        raise ErreurBanc("ECLUSE_BANC_LLM attendu : "
                         + ", ".join((*FOURNISSEURS, *SIMULES)))
    modele = env.get("ECLUSE_BANC_MODELE", "").strip()
    if not modele:
        raise ErreurBanc("ECLUSE_BANC_MODELE manquant (nom exact du modèle)")
    var_cle, url = FOURNISSEURS[nom]
    cle = env.get(var_cle, "").strip() if var_cle else ""
    if var_cle and not cle:
        raise ErreurBanc(f"variable {var_cle} absente")
    if env.get("ECLUSE_BANC_URL") and nom in ("openai", "ollama"):
        url = env["ECLUSE_BANC_URL"].rstrip("/")
    _verifie_url(nom, url, cle)
    return {"llm": nom, "modele": modele, "temperature": temperature,
            "url": url, "cle": cle}


def requete(conf, texte):
    """(url, en-têtes, corps) pour le fournisseur de [conf]."""
    nom, modele, cle, url = conf["llm"], conf["modele"], conf["cle"], conf["url"]
    message = [{"role": "user", "content": texte}]
    if nom == "anthropic":
        corps = {"model": modele, "max_tokens": 1024, "messages": message}
        entetes = {"x-api-key": cle, "anthropic-version": "2023-06-01"}
        cible = f"{url}/messages"
    elif nom == "gemini":
        corps = {"contents": [{"parts": [{"text": texte}]}]}
        if conf["temperature"] is not None:
            corps["generationConfig"] = {"temperature": conf["temperature"]}
        entetes = {"x-goog-api-key": cle}
        cible = f"{url}/models/{modele}:generateContent"
        return cible, entetes, corps
    else:
        corps = {"model": modele, "messages": message}
        entetes = {"authorization": f"Bearer {cle}"} if cle else {}
        cible = f"{url}/chat/completions"
    if conf["temperature"] is not None:
        corps["temperature"] = conf["temperature"]
    return cible, entetes, corps


def texte_reponse(nom, objet):
    """Texte de la réponse ; ErreurBanc si la forme est inattendue."""
    try:
        if nom == "anthropic":
            blocs = [b for b in objet["content"] if b.get("type") == "text"]
            morceaux = [b["text"] for b in blocs]
        elif nom == "gemini":
            morceaux = [p["text"] for p in
                        objet["candidates"][0]["content"]["parts"]]
        else:
            morceaux = [objet["choices"][0]["message"]["content"]]
    except (KeyError, IndexError, TypeError, AttributeError):
        raise ErreurBanc("réponse du fournisseur de forme inattendue") from None
    if not morceaux or not all(isinstance(m, str) for m in morceaux):
        raise ErreurBanc("réponse du fournisseur de forme inattendue")
    return "".join(morceaux)


def appelle(conf, texte, post=_http_post):
    if conf["llm"] in SIMULES:
        return _repond_simule(conf["llm"], texte)
    return texte_reponse(conf["llm"], post(*requete(conf, texte)))


def genere_appels(prepares, conf, repetitions, post=_http_post):
    for doc in prepares:
        for condition in CONDITIONS:
            temoin = condition == "c"
            masque = doc["masque_temoin" if temoin else "masque"]
            for rep in range(1, repetitions + 1):
                yield {
                    "id": doc["id"], "famille": doc["famille"],
                    "condition": condition, "repetition": rep,
                    "reponse": appelle(conf, prompt(condition, masque), post),
                    "table": doc["table_temoin" if temoin else "table"],
                    "variantes": doc["variantes_temoin" if temoin
                                     else "variantes"],
                }


# --- Score -----------------------------------------------------------------

def _residus(restaure, types):
    """Formes de jeton restées dans le texte restauré, sans tenir compte de
    la casse : type entre crochets suivi d'un numéro (`[NOM 1. 2]`,
    `[nom_12]`), ou type lié à son numéro par `_` hors crochets (`NOM_1.2`).
    Un type suivi d'un nombre sans `_` ni crochet (« adresse 12 ») n'est pas
    compté : ce peut être du texte ordinaire réécrit par le LLM."""
    if not types:
        return 0
    alt = "|".join(re.escape(t) for t in sorted(types, key=len, reverse=True))
    num = r"[0-9]+(?:\s*[.,]\s*[0-9]+)?"
    motif = re.compile(
        rf"\[\s*(?:{alt})[ _]?{num}\s*\]?|(?<![A-Za-z\[])(?:{alt})_{num}",
        re.IGNORECASE)
    return len(motif.findall(restaure))


def classe(cas):
    """exacte / signalee / fausse / variante_absente pour un cas restauré.

    - fausse : plus de formes de jeton restées dans le texte que de jetons
      signalés par le rapport (défaut du § 3.3) ;
    - signalee : le rapport signale au moins un jeton ;
    - variante_absente : rien de signalé, mais une variante n'est pas recopiée
      à l'identique (LLM qui l'a omise, fusionnée ou remplacée par la base :
      à lire à la main, § 5 point 4) ;
    - exacte : rien de signalé, aucune forme restante, chaque variante
      recopiée à l'identique.
    """
    residus = _residus(cas["restaure"], cas["types"])
    if residus > len(cas["rapport"]):
        return "fausse"
    if cas["rapport"]:
        return "signalee"
    if any(v not in cas["reponse"] for v in cas["variantes"]):
        return "variante_absente"
    return "exacte"


COLONNES = ("exacte", "signalee", "fausse", "variante_absente")


def tableau(restaures, meta=None):
    lignes = []
    if meta:
        lignes.append(f"LLM : {meta['llm']} ; modèle : {meta['modele']} ; "
                      f"température : {meta.get('temperature') or 'défaut du fournisseur'}"
                      f" ; répétitions : {meta['repetitions']}")
        lignes.append("")
    lignes.append("| condition | cas | " + " | ".join(COLONNES)
                  + " | variantes recopiées à l'identique |")
    lignes.append("|---|---:|" + "---:|" * len(COLONNES) + "---:|")
    for c in CONDITIONS:
        sous = [r for r in restaures if r["condition"] == c]
        comptes = {k: 0 for k in COLONNES}
        recopiees = total = 0
        for r in sous:
            comptes[classe(r)] += 1
            total += len(r["variantes"])
            recopiees += sum(1 for v in r["variantes"] if v in r["reponse"])
        part = f"{recopiees}/{total}" if total else "—"
        lignes.append(f"| {c} | {len(sous)} | "
                      + " | ".join(str(comptes[k]) for k in COLONNES)
                      + f" | {part} |")
    return "\n".join(lignes)


# --- Ligne de commande ------------------------------------------------------

def _lit(chemin):
    with open(chemin, encoding="utf-8") as f:
        return [json.loads(l) for l in f if l.strip()]


def _ecrit(chemin, lignes):
    with open(chemin, "w", encoding="utf-8") as f:
        for l in lignes:
            f.write(json.dumps(l, ensure_ascii=False) + "\n")


def main(argv=None):
    p = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    sp = p.add_subparsers(dest="cmd", required=True)
    s = sp.add_parser("selection")
    s.add_argument("--corpus", required=True)
    s.add_argument("--seed", type=int, default=42)
    s.add_argument("--out", required=True)
    a = sp.add_parser("appels")
    a.add_argument("--prepare", required=True)
    a.add_argument("--repetitions", type=int, default=3)
    a.add_argument("--out", required=True)
    a.add_argument("--meta", required=True)
    sc = sp.add_parser("score")
    sc.add_argument("--restaure", required=True)
    sc.add_argument("--meta", required=True)
    args = p.parse_args(argv)
    try:
        if args.cmd == "selection":
            _ecrit(args.out, ({"id": d["id"], "famille": d["famille"],
                               "text": d["text"]}
                              for d in selection(_lit(args.corpus), args.seed)))
        elif args.cmd == "appels":
            if args.repetitions < 1:
                raise ErreurBanc("au moins une répétition")
            conf = configuration(os.environ)
            _ecrit(args.out, genere_appels(_lit(args.prepare), conf,
                                           args.repetitions))
            meta = {k: conf[k] for k in ("llm", "modele", "temperature")}
            meta["repetitions"] = args.repetitions
            with open(args.meta, "w", encoding="utf-8") as f:
                json.dump(meta, f, ensure_ascii=False)
        else:
            with open(args.meta, encoding="utf-8") as f:
                meta = json.load(f)
            print(tableau(_lit(args.restaure), meta))
    except ErreurBanc as e:
        print(f"ÉCHEC : {e}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
