"""P2-1904 : met à part les dates de naissance vraies d'un témoin.

Les témoins « mots-nombres » n'annotent aucune entité, mais leurs phrases
« Né le … » portent une vraie date de naissance : la masquer est juste. Le
générateur note ses bornes dans `date_vraie` (à part de `entities`, qui reste
vide : les témoins restent des témoins), et les scoreurs s'en servent pour ne
pas la compter « à tort ».
"""

TYPES = ("date_naissance", "dateNaissance")


def separe(doc, entites):
    """(vraies, à tort) parmi les entités prédites sur `doc`.

    Une entité est vraie si elle est une date de naissance qui tient dans les
    bornes annotées : un masquage qui déborde reste à tort. Les prédictions sans
    position (`run_faux_accords.dart`, `[type, confiance, provenance]`) sont
    jugées sur le type seul.
    """
    bornes = doc.get("date_vraie")
    vraies, a_tort = [], []
    for e in entites:
        if isinstance(e, dict):
            juste = (bornes is not None and e["type"] in TYPES
                     and bornes["start"] <= e["start"]
                     and e["end"] <= bornes["end"])
        else:
            juste = bornes is not None and e[0] in TYPES
        (vraies if juste else a_tort).append(e)
    return vraies, a_tort


def mention(corpus, trouvees):
    """Suffixe des lignes de score ; vide si le corpus n'annote aucune date."""
    total = sum(1 for d in corpus if "date_vraie" in d)
    if not total:
        return ""
    return (" ; à part, dates de naissance vraies masquées : "
            f"{trouvees} / {total}")
