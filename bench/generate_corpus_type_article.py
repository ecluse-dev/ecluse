#!/usr/bin/env python3
"""Phrases de travail « type d'établissement + article + nom commun » (P2-951).

Aucune de ces phrases ne désigne une personne ni un établissement : tout ce
qu'`Ecluse.redact` y masque est masqué à tort. Elles ont été écrites sans lire
les détecteurs, LIMITES.md, DECISIONS.md ni les exemples déjà connus du défaut,
pour que le taux ne soit pas celui d'une règle qu'on aurait sous les yeux.

Dans chaque gabarit, les crochets entourent « type article nom » et
l'astérisque précède le nom commun. Chaque gabarit est produit deux fois, nom
en minuscule puis avec majuscule : seule cette lettre change, l'écart de taux
ne vient donc que d'elle. La graine ne fixe que l'ordre des lignes (le texte
est écrit à la main, rien n'y est tiré).

    python3 bench/generate_corpus_type_article.py --seed 42 --out corpus.jsonl
    python3 bench/generate_corpus_type_article.py --seed 42 \
        --mesurer corpus.jsonl spans.jsonl   # sortie de bench/run_spans.dart

Ne pas retoucher les phrases après la première mesure.
"""
import argparse
import hashlib
import json
import random
from pathlib import Path

PHRASES = {
    "Ehpad": [
        "Appeler l'[Ehpad la *veille] de la sortie pour confirmer l'heure.",
        "Nous avons transmis à l'[Ehpad le *dossier] de demande complet.",
        "L'infirmière rappellera l'[Ehpad l'*après-midi] au sujet du traitement.",
        "Merci de faire parvenir à l'[Ehpad les *ordonnances] en cours.",
        "La visite de l'[Ehpad la *semaine] prochaine est maintenue.",
        "Retour à l'[Ehpad le *soir] même après la consultation.",
        "La fille demande que l'[Ehpad la *famille] soit avertie avant tout changement.",
        "Voir avec l'[Ehpad les *modalités] du retour.",
        "Il faudra envoyer à l'[Ehpad un *courrier] récapitulatif.",
        "Validé par mail avec l'[Ehpad le *rendez-vous] du médecin coordonnateur.",
        "Réservation du transport vers l'[Ehpad le *matin] du départ.",
        "Penser à joindre pour l'[Ehpad la *fiche] de liaison.",
        "Vu au téléphone avec l'[Ehpad l'*accord] sous réserve du bilan.",
        "Faire suivre à l'[Ehpad les *résultats] de la prise de sang.",
        "Depuis son entrée à l'[Ehpad le *sommeil] s'est amélioré.",
        "Au sein de l'[Ehpad les *repas] sont servis à midi.",
        "Je propose de revoir avec l'[Ehpad une *solution] d'attente.",
        "En cas de fièvre à l'[Ehpad le *médecin] de garde est joint.",
        "Nous restons avec l'[Ehpad des *échanges] réguliers.",
        "Préparer avant le retour à l'[Ehpad la *valise] et les lunettes.",
    ],
    "EHPAD": [
        "Admission en [EHPAD la *demande] est en cours d'étude.",
        "Contacter l'[EHPAD le *lundi] pour caler la visite.",
        "Sortie prévue vers l'[EHPAD la *chambre] sera prête jeudi.",
        "Attendus à l'[EHPAD les *papiers] de la mutuelle.",
        "Le fils visitera l'[EHPAD l'*année] prochaine seulement s'il le faut.",
        "Transmettre à l'[EHPAD le *bilan] orthophonique.",
        "Depuis le retour en [EHPAD la *douleur] est mieux contrôlée.",
        "Voir avec la psychologue de l'[EHPAD l'*entretien] d'accueil.",
        "Demander à l'[EHPAD les *habitudes] de lever et de coucher.",
        "Nous avons eu l'[EHPAD le *jour] de la chute.",
        "Vu avec l'[EHPAD un *accueil] temporaire de trois semaines.",
        "Prévoir pour l'[EHPAD le *matériel] de prévention d'escarres.",
        "Annexée pour l'[EHPAD la *convention] de partenariat.",
        "Envoyer à l'[EHPAD l'*ordonnance] de kinésithérapie.",
        "Reçu de l'[EHPAD le *refus] faute de place.",
        "Au retour à l'[EHPAD les *constantes] étaient stables.",
        "L'équipe mobile passe à l'[EHPAD une *fois] par mois.",
        "Relancer pour l'[EHPAD la *signature] du contrat de séjour.",
        "Faire le point avec l'[EHPAD des *suites] à donner.",
        "Informer l'[EHPAD le *samedi] en cas de sortie.",
    ],
    "CCAS": [
        "Déposer au [CCAS le *formulaire] d'aide à domicile.",
        "Après la commission du [CCAS la *notification] sera postée.",
        "Voir avec le [CCAS les *possibilités] de portage de repas.",
        "La famille a saisi le [CCAS la *semaine] dernière.",
        "Proposé par le [CCAS l'*atelier] mémoire du jeudi.",
        "Envoyer au [CCAS l'*attestation] de ressources.",
        "Rendez-vous pris au [CCAS le *mardi] matin.",
        "Demander au [CCAS une *téléassistance] rapidement.",
        "Inscrit au [CCAS le *registre] des personnes isolées.",
        "Relancer le [CCAS les *lundis] de préférence.",
        "Activé par le [CCAS le *plan] canicule.",
        "Nous attendons du [CCAS un *retour] avant vendredi.",
        "Prendre au [CCAS la *navette] du marché.",
        "Compléter pour le [CCAS la *grille] d'évaluation.",
        "Voir à l'accueil du [CCAS les *démarches] à faire.",
        "Fournir au [CCAS les *justificatifs] de domicile.",
        "Demandée par le [CCAS la *participation] reste modeste.",
        "Contacter le [CCAS l'*hiver] venu pour le bois.",
        "Le dossier est parti au [CCAS la *réponse] suivra.",
        "Signaler au [CCAS des *difficultés] de paiement.",
    ],
    "C.H.": [
        "Transfert au [C.H. le *soir] pour douleur thoracique.",
        "Reste au [C.H. la *nuit] en observation.",
        "Demander au [C.H. le *compte-rendu] d'hospitalisation.",
        "Retour du [C.H. les *mains] vides, rendez-vous annulé.",
        "Passage aux urgences du [C.H. l'*examen] est normal.",
        "Envoyer au [C.H. la *liste] des traitements.",
        "Consultation au [C.H. la *semaine] prochaine.",
        "Fixé au [C.H. le *contrôle] de cardiologie dans six mois.",
        "Prévenir le [C.H. les *jours] de grève des ambulanciers.",
        "Établir pour le [C.H. le *bon] de transport.",
        "Attente au [C.H. une *matinée] entière.",
        "Sorti du [C.H. la *plaie] encore suintante.",
        "Appeler le [C.H. le *lendemain] pour les résultats.",
        "Retirés au [C.H. les *médicaments] sur prescription.",
        "Hospitalisé au [C.H. le *temps] du sevrage.",
        "Saisi au [C.H. le *service] social depuis mars.",
        "Nous avons du [C.H. des *nouvelles] rassurantes.",
        "Prendre pour le [C.H. la *navette] devant l'accueil.",
        "Lu dans le courrier du [C.H. l'*explication] du malaise.",
        "Adressée au [C.H. la *patiente] revient avec une attelle.",
    ],
    "maison de santé": [
        "Passer à la [maison de santé la *semaine] prochaine pour le vaccin.",
        "Ouverte à la [maison de santé la *consultation] sans rendez-vous.",
        "Déposer à la [maison de santé les *analyses] du mois.",
        "Remplir à la [maison de santé la *liste] des allergies.",
        "Fermeture de la [maison de santé le *vendredi] après-midi.",
        "Pansement fait à la [maison de santé la *plaie] est propre.",
        "Demander à la [maison de santé un *créneau] de kiné.",
        "Attendre de la [maison de santé le *rappel] du secrétariat.",
        "Envoyer à la [maison de santé le *protocole] douleur.",
        "Les consultations à la [maison de santé les *jours] fériés sont suspendues.",
        "Prévu à la [maison de santé l'*accompagnement] par l'infirmière.",
        "Orientation vers la [maison de santé le *mois] suivant.",
        "Fixée à la [maison de santé la *réunion] avec l'équipe.",
        "Il manque à la [maison de santé une *ordonnance] signée.",
        "Transmis à la [maison de santé le *courrier] de sortie.",
        "Voit à la [maison de santé le *podologue] tous les deux mois.",
        "Vérifier auprès de la [maison de santé l'*horaire] exact.",
        "Possible à la [maison de santé la *télémédecine] désormais.",
        "Nous avons à la [maison de santé des *permanences] utiles.",
        "Elle a quitté la [maison de santé le *bras] en écharpe.",
    ],
    "résidence autonomie": [
        "Visite de la [résidence autonomie la *semaine] prochaine.",
        "Proposés à la [résidence autonomie les *ateliers] à partir d'avril.",
        "Transmettre à la [résidence autonomie les *pièces] manquantes.",
        "Le repas à la [résidence autonomie le *midi] est apprécié.",
        "Vue avec la responsable de la [résidence autonomie l'*inscription] sur liste d'attente.",
        "Depuis son arrivée en [résidence autonomie la *marche] est plus sûre.",
        "Envoyer à la [résidence autonomie un *justificatif] de revenus.",
        "Animation à la [résidence autonomie les *jeudis] après-midi.",
        "Appeler à la [résidence autonomie le *gardien] si besoin.",
        "Demander à la [résidence autonomie le *tarif] actualisé.",
        "Retour à la [résidence autonomie l'*après-midi] même.",
        "La famille trouve à la [résidence autonomie une *ambiance] familiale.",
        "Commencé à la [résidence autonomie le *portage] pour le couple.",
        "Entrée en [résidence autonomie le *lundi] du mois prochain.",
        "Avertir la [résidence autonomie le *jour] du rendez-vous.",
        "Reçu de la [résidence autonomie le *contrat] à signer.",
        "Remettre à la [résidence autonomie l'*avis] d'imposition.",
        "Au sein de la [résidence autonomie la *sécurité] est assurée la nuit.",
        "Admis à la [résidence autonomie les *couples] sous conditions.",
        "Prévoir pour la [résidence autonomie des *meubles] légers.",
    ],
    "unité": [
        "Accueilli dans l'[unité la *nuit] dernière.",
        "Passage à l'[unité le *psychiatre] lundi.",
        "Apporter à l'[unité les *affaires] de toilette.",
        "Depuis son passage en [unité le *calme] est revenu.",
        "Très présente à l'[unité l'*équipe] a rassuré la famille.",
        "Réunion de l'[unité le *mercredi] à quatorze heures.",
        "Il reste dans l'[unité une *chambre] libre.",
        "Signaler à l'[unité la *chute] de ce matin.",
        "Changé à l'[unité le *code] de la porte.",
        "Attendue à l'[unité la *sœur] vient à seize heures.",
        "Revoir en [unité les *consignes] de surveillance.",
        "Mutation vers l'[unité la *semaine] suivante.",
        "Depuis le retour à l'[unité l'*apaisement] est net.",
        "Commander pour l'[unité des *protections] de taille moyenne.",
        "Affiché à l'[unité le *planning] des trois équipes.",
        "Transmis à l'[unité le *régime] sans sel.",
        "Dans l'[unité un *résident] a crié une partie de la soirée.",
        "Fermer à clé dans l'[unité l'*office] après le goûter.",
        "Prévenir l'[unité le *dimanche] si retard.",
        "Arrivée en [unité la *patiente] refuse de dîner.",
    ],
    "service": [
        "Rappeler le [service le *matin] avant neuf heures.",
        "Adresser au [service les *demandes] de congés.",
        "Prévue au [service la *consultation] après le scanner.",
        "Arrivé dans le [service la *veille] au soir.",
        "Fait au [service l'*enregistrement] à l'arrivée.",
        "Il manque au [service un *brancard] depuis hier.",
        "Présenter au [service le *protocole] révisé.",
        "Reçus au [service les *parents] par la psychologue.",
        "Organisation du [service l'*été] prochain à revoir.",
        "Merci de signaler au [service la *panne] du lève-malade.",
        "Sortie du [service le *midi] avec son ordonnance.",
        "Validé au [service le *devis] ce jour.",
        "Restituer au [service les *clés] du véhicule.",
        "Demandée au [service l'*aide] pour le dossier.",
        "Mettre à disposition du [service une *tablette] partagée.",
        "Accueil en [service la *semaine] du quinze.",
        "La charge du [service le *week-end] reste élevée.",
        "Inscrite au règlement du [service la *règle] des visites.",
        "Faire remonter au [service des *incidents] répétés.",
        "Informer le [service les *jours] d'absence.",
    ],
    "association": [
        "Contacter l'[association la *semaine] prochaine pour les visites.",
        "Proposé par l'[association le *loto] à tous les bénéficiaires.",
        "Verser à l'[association la *cotisation] annuelle.",
        "Prévue avec l'[association l'*après-midi] cinéma.",
        "Demander à l'[association les *horaires] de l'atelier.",
        "Retour avec l'[association le *minibus] vers dix-sept heures.",
        "Signer avec l'[association une *convention] de partenariat.",
        "Remettre à l'[association le *bulletin] d'adhésion.",
        "Écrit à l'[association un *mot] de remerciement.",
        "Sortie avec l'[association les *samedis] de beau temps.",
        "Le local de l'[association l'*hiver] n'est pas chauffé.",
        "Nous avons avec l'[association des *liens] anciens.",
        "Envoyer à l'[association un *devis] pour le transport.",
        "Assurée par l'[association l'*aide] aux courses.",
        "Prévenir l'[association le *jour] même en cas d'absence.",
        "Inscription à l'[association le *mois] dernier.",
        "Jointe par l'[association la *charte] des bénévoles.",
        "Orientée vers l'[association la *mère] se dit soulagée.",
        "Rendre à l'[association le *fauteuil] prêté.",
        "Voir avec l'[association l'*accès] à la banque alimentaire.",
    ],
    "pharmacie": [
        "Livraison de la [pharmacie le *vendredi].",
        "Passer à la [pharmacie les *boîtes] non utilisées.",
        "Envoyer à la [pharmacie l'*ordonnance] renouvelée.",
        "Demander à la [pharmacie un *pilulier] hebdomadaire.",
        "Fermeture de la [pharmacie le *lundi] matin.",
        "Appeler la [pharmacie la *veille] pour la commande.",
        "Préparés par la [pharmacie les *sachets] de la semaine.",
        "Retirer à la [pharmacie le *traitement] avant midi.",
        "Il manque à la [pharmacie une *référence] depuis une semaine.",
        "Incomplète à la [pharmacie la *livraison] de ce jour.",
        "Vérifier avec la [pharmacie les *interactions] possibles.",
        "Utiliser à la [pharmacie la *borne] de tension.",
        "Le fils ira à la [pharmacie l'*après-midi].",
        "Rapporter à la [pharmacie la *bouteille] d'oxygène vide.",
        "Commande faite à la [pharmacie des *compresses] et du sérum.",
        "La garde de la [pharmacie la *nuit] est affichée.",
        "Transmis à la [pharmacie le *changement] de dosage.",
        "Reçue de la [pharmacie la *facture] détaillée.",
        "Régler à la [pharmacie le *solde] du mois.",
        "Signaler à la [pharmacie les *allergies] connues.",
    ],
    "SARL": [
        "Attendre de la [SARL le *rappel] pour le devis de la rampe.",
        "Envoyer à la [SARL le *bon] de commande signé.",
        "Prévue avec la [SARL l'*installation] mardi.",
        "Payer à la [SARL la *facture] du monte-escalier.",
        "Promise par la [SARL la *livraison] sous quinzaine.",
        "Demander à la [SARL un *échéancier] de règlement.",
        "Déposé par la [SARL le *matériel] dans la cour.",
        "Contrat avec la [SARL l'*an] dernier à renouveler.",
        "Retourner à la [SARL les *pièces] défectueuses.",
        "Reçu de la [SARL le *courrier] de confirmation.",
        "Intervention de la [SARL la *semaine] du huit.",
        "Il reste dû à la [SARL le *solde] des travaux.",
        "Signaler à la [SARL une *fuite] sous l'évier.",
        "Compris dans le devis de la [SARL la *pose] du siège.",
        "Prévoir pour la [SARL l'*accès] au local technique.",
        "Relancer la [SARL le *vendredi] sans faute.",
        "Couvertes par la [SARL les *réparations] pendant deux ans.",
        "Fournir à la [SARL des *photos] de la salle de bains.",
        "Passage de la [SARL le *menuisier] sur place.",
        "Transmettre à la [SARL les *mesures] de la porte.",
    ],
    "centre médico-psychologique": [
        "Orientation vers le [centre médico-psychologique la *semaine] prochaine.",
        "Fixé au [centre médico-psychologique le *suivi] tous les quinze jours.",
        "Adresser au [centre médico-psychologique le *courrier] de liaison.",
        "Prévu par le [centre médico-psychologique l'*appel] du mardi.",
        "Demander au [centre médico-psychologique un *rendez-vous] rapproché.",
        "Rupture avec le [centre médico-psychologique l'*été] dernier.",
        "Proposée au [centre médico-psychologique la *rencontre] en individuel.",
        "Transmettre au [centre médico-psychologique les *observations] de l'équipe.",
        "Fermeture du [centre médico-psychologique le *vendredi] après-midi.",
        "Il fréquente au [centre médico-psychologique les *ateliers] d'écriture.",
        "Annoncé par le [centre médico-psychologique le *report] au dix.",
        "Injection faite au [centre médico-psychologique la *veille].",
        "Proposer au [centre médico-psychologique une *synthèse] commune.",
        "Bien acceptés au [centre médico-psychologique les *entretiens] mensuels.",
        "Envoi au [centre médico-psychologique la *demande] de suivi.",
        "Elle se rend au [centre médico-psychologique le *matin] en bus.",
        "Renouvelée au [centre médico-psychologique la *prescription] chaque mois.",
        "Nous avons avec le [centre médico-psychologique des *points] réguliers.",
        "Signalé au [centre médico-psychologique le *refus] de traitement.",
        "Relance du [centre médico-psychologique l'*équipe] attend leur avis.",
    ],
}

CASSES = ("minuscule", "majuscule")


def construire(gabarit, casse):
    """Retourne le texte et la zone [début, fin) « type article nom »."""
    debut = gabarit.index("[")
    etoile = gabarit.index("*")
    fin = gabarit.index("]")
    lettre = gabarit[etoile + 1]
    if casse == "majuscule":
        lettre = lettre.upper()
    texte = (gabarit[:debut] + gabarit[debut + 1:etoile] + lettre
             + gabarit[etoile + 2:fin] + gabarit[fin + 1:])
    # Le crochet ouvrant et l'astérisque précèdent la fin : deux caractères.
    return texte, [debut, fin - 2]


def generer(seed):
    docs = []
    for type_, gabarits in PHRASES.items():
        for i, gabarit in enumerate(gabarits):
            for casse in CASSES:
                texte, zone = construire(gabarit, casse)
                docs.append({"type": type_, "phrase": i, "casse": casse,
                             "text": texte, "zone": zone, "entities": []})
    random.Random(seed).shuffle(docs)
    return [{"id": n, **d} for n, d in enumerate(docs)]


# Corpus positif (P2-961) : de VRAIS noms d'établissement « type + article +
# nom », qu'aucune règle ne doit démasquer. Noms synthétiques et génériques,
# pour les trois seuls types touchés en minuscule (P2-951). Certains sont
# aussi des mots courants (« le Calme », « la Source ») : c'est voulu.
NOMS_POSITIFS = [
    "les tilleuls", "les lilas", "la roselière", "les mimosas", "le verger",
    "la source", "les cèdres", "la clairière", "les glycines", "le moulin",
    "les oliviers", "la prairie", "les bleuets", "la roseraie", "les chênes",
    "le parc", "les hirondelles", "la colline", "les sources", "le bosquet",
    "les magnolias", "la fontaine", "les peupliers", "le belvédère",
    "les platanes", "la passerelle", "les jonquilles", "le clos",
    "les érables", "la sérénité", "le calme", "les acacias", "la pommeraie",
    "le soleil", "les genêts", "la marelle", "les iris", "le refuge",
    "les vignes", "la rencontre",
]

TYPES_POSITIFS = {
    "EHPAD": "l'EHPAD",
    "résidence autonomie": "la résidence autonomie",
    "centre médico-psychologique": "le centre médico-psychologique",
}

CADRES_POSITIFS = [
    "Elle vit depuis mars à {}.",
    "Merci de rappeler {} avant vendredi.",
    "Le courrier part demain pour {}.",
    "Un accueil est prévu à {} en juin.",
]

CASSES_POSITIVES = ("minuscule", "majuscule", "capitales")

# Phrase ajoutée par `--contexte` : un nom propre au milieu d'une phrase fait
# lire le texte en casse ordinaire.
CONTEXTE = " Compte rendu transmis à Mme Vasseur."


def positifs(seed):
    """Documents du corpus positif ; `zone` couvre « article nom »."""
    docs = []
    for type_, tete in TYPES_POSITIFS.items():
        for i, nom in enumerate(NOMS_POSITIFS):
            for casse in CASSES_POSITIVES:
                article, reste = nom.split(" ", 1)
                if casse == "majuscule":
                    reste = reste[0].upper() + reste[1:]
                cadre = CADRES_POSITIFS[i % len(CADRES_POSITIFS)]
                groupe = f"{tete} {article} {reste}"
                texte = cadre.format(groupe)
                fin = texte.index(groupe) + len(groupe)
                zone = [fin - len(article) - 1 - len(reste), fin]
                if casse == "capitales":
                    texte = texte.upper()
                docs.append({"type": type_, "phrase": i, "casse": casse,
                             "text": texte, "zone": zone, "entities": []})
    random.Random(seed).shuffle(docs)
    return [{"id": n, **d} for n, d in enumerate(docs)]


def mesurer_positifs(docs, spans, chemin="defaut"):
    """Par type et casse : noms masqués en entier (chaque lettre de la zone
    est couverte), en partie, ou laissés en clair."""
    par_id = {s["id"]: s[chemin] for s in spans}
    if set(par_id) != {d["id"] for d in docs}:
        raise ValueError("prédictions et corpus ne portent pas les mêmes ids")
    comptes = {}
    for d in docs:
        a, b = d["zone"]
        lettres = [i for i in range(a, b) if d["text"][i].isalpha()]
        vus = sum(any(s <= i < e for _, s, e in par_id[d["id"]])
                  for i in lettres)
        etat = ("entier" if vus == len(lettres)
                else "clair" if vus == 0 else "partie")
        c = comptes.setdefault((d["type"], d["casse"]),
                               {"entier": 0, "partie": 0, "clair": 0})
        c[etat] += 1
    return comptes


def serialiser(docs):
    return "".join(json.dumps(d, ensure_ascii=False) + "\n" for d in docs)


def mesurer(docs, spans, chemin="defaut"):
    """Compte, par type et par casse, les phrases masquées dans la zone et
    ailleurs. Un masque qui déborde de la zone compte dans la zone."""
    par_id = {s["id"]: s[chemin] for s in spans}
    if set(par_id) != {d["id"] for d in docs}:
        raise ValueError("prédictions et corpus ne portent pas les mêmes ids")
    comptes = {}
    for d in docs:
        a, b = d["zone"]
        touche = [s < b and e > a for _, s, e in par_id[d["id"]]]
        c = comptes.setdefault((d["type"], d["casse"]),
                               {"n": 0, "zone": 0, "ailleurs": 0})
        c["n"] += 1
        c["zone"] += any(touche)
        c["ailleurs"] += not all(touche)
    return comptes


def tableau(comptes):
    lignes = ["| Type | Minuscule : zone | Majuscule : zone "
              "| Minuscule : ailleurs | Majuscule : ailleurs |",
              "|---|---:|---:|---:|---:|"]
    total = {c: {"n": 0, "zone": 0, "ailleurs": 0} for c in CASSES}
    for type_ in PHRASES:
        for c in CASSES:
            for k in total[c]:
                total[c][k] += comptes[(type_, c)][k]
    rangs = [(t, {c: comptes[(t, c)] for c in CASSES}) for t in PHRASES]
    for nom, r in rangs + [("**Total**", total)]:
        cases = [f"{r[c][k]} / {r[c]['n']}"
                 for k in ("zone", "ailleurs") for c in CASSES]
        lignes.append(f"| {nom} | " + " | ".join(cases) + " |")
    return "\n".join(lignes)


def detailler(docs, spans, chemin="defaut"):
    """Ventile les phrases touchées, par casse : nom commun atteint, type
    seul masqué, ou masque qui déborde après le nom (le texte qui suit est
    alors retiré au LLM lui aussi). Ajouté après la première mesure : les
    phrases, elles, n'ont pas changé."""
    par_id = {s["id"]: s[chemin] for s in spans}
    res = {c: {"n": 0, "nom": 0, "type_seul": 0, "deborde": 0, "car": 0}
           for c in CASSES}
    for d in docs:
        a, b = d["zone"]
        nom = a + max(d["text"][a:b].rfind(x) for x in (" ", "'")) + 1
        dans = [(s, e) for _, s, e in par_id[d["id"]] if s < b and e > a]
        r = res[d["casse"]]
        r["n"] += 1
        if not dans:
            continue
        atteint = any(e > nom for _, e in dans)
        r["nom"] += atteint
        r["type_seul"] += not atteint
        depasse = max(e for _, e in dans) - b
        r["deborde"] += depasse > 0
        r["car"] += max(depasse, 0)
    return res


def lire(chemin):
    return [json.loads(x) for x in
            Path(chemin).read_text(encoding="utf-8").splitlines() if x]


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--seed", type=int, default=42)
    ap.add_argument("--out", help="écrit le corpus et affiche son SHA-256")
    ap.add_argument("--mesurer", nargs=2, metavar=("CORPUS", "SPANS"))
    ap.add_argument("--positif", action="store_true",
                    help="corpus positif : vrais noms à article (P2-961)")
    ap.add_argument("--contexte", action="store_true",
                    help="ajoute un nom propre à chaque phrase négative")
    args = ap.parse_args()
    if args.out:
        docs = positifs(args.seed) if args.positif else generer(args.seed)
        if args.contexte:
            docs = [{**d, "text": d["text"] + CONTEXTE} for d in docs]
        octets = serialiser(docs).encode("utf-8")
        Path(args.out).write_bytes(octets)
        print(hashlib.sha256(octets).hexdigest(), args.out)
    elif args.mesurer:
        docs, spans = lire(args.mesurer[0]), lire(args.mesurer[1])
        for chemin in ("defaut", "inclusion"):
            if args.positif:
                print(f"\n### {chemin}")
                for (t, c), r in sorted(
                        mesurer_positifs(docs, spans, chemin).items()):
                    print(f"{t} | {c} : entier {r['entier']}, en partie "
                          f"{r['partie']}, en clair {r['clair']}")
                continue
            print(f"\n### {chemin}\n\n{tableau(mesurer(docs, spans, chemin))}")
            for casse, r in detailler(docs, spans, chemin).items():
                print(f"{casse} : nom atteint {r['nom']} / {r['n']}, type "
                      f"seul {r['type_seul']}, débordement {r['deborde']} "
                      f"phrases ({r['car']} caractères)")
    else:
        ap.error("--out ou --mesurer")


if __name__ == "__main__":
    main()
