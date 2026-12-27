# Matière première pour l'AIPD : mesures d'Écluse

Textes types : version 3. Modèle suivi : CNIL, « Analyse d'impact relative à la protection des données (AIPD) 2 : les modèles », consulté le 08/12/2026 (référence : agent/specs/P2-419-reference-cnil.md).

## Mentions

- Cet export n'atteste pas la conformité au RGPD et ne remplace ni un registre des activités de traitement ni une analyse d'impact.
- Les comptes sont ceux des entités détectées, pas des données présentes : un type jamais détecté n'apparaît pas, ce qui ne signifie pas qu'il n'a pas été traité.
- Il ne dit rien du traitement après Écluse (fournisseur du LLM, conservation chez lui).
- La vérification de chaîne ne détecte ni la troncature en fin de journal ni une réécriture complète ; l'horodatage vient de l'horloge de l'appareil.
- Un changement de version du moteur ne change pas les garanties du journal, mais les détections avant et après ne sont pas comparables.
- La nature juridique de ce journal n'est pas établie (à valider par le responsable de traitement) : ne pas le publier comme une preuve.
- Aucune valeur tirée des textes traités n'est recopiée dans le journal : des comptes, des types, des versions et une empreinte chaînée. Les nombres affichés (comptes, versions) sont ceux que l'application a écrits dans le journal ; une application qui détourne l'API peut y écrire des nombres arbitraires. Voir LIMITES.md, « canaux numériques composables du journal d'audit ».
- Ce document suit les rubriques du modèle de la CNIL ; il ne reprend pas son texte et n'a pas été validé par elle.

Légende : E = fait mesuré dans le journal ; T = texte type ; R = case laissée vide. Une entrée du journal = un appel à Écluse (pas un envoi au LLM). Les numéros et intitulés courts des cases (1.2, 2.1, 3.2…) sont des libellés de repérage.

## Étude du contexte

### 1.1 Description, finalités, enjeux, responsable [R]

Case vide : au responsable de traitement.

### 1.1 Référentiels applicables [T]

Protection des données dès la conception et sécurité du traitement (RGPD, articles 25 et 32). Écluse n'affirme aucun référentiel sectoriel (à valider par le responsable de traitement).

### 1.2 Données [E]

- Entités détectées par type (les comptes sont ceux des détections, pas des données présentes ; un compte inférieur à 5 est donné « moins de 5 ») :
  - iban : 6
  - nir : 12
  - nom : moins de 5

### 1.2 Destinataires [R]

Case vide : au responsable de traitement.

### 1.2 Durées de conservation [R]

Case vide : au responsable de traitement.

### 1.2 Processus et supports [T]

Écluse s'exécute dans l'application : lorsque l'application passe ses textes par Écluse, la détection et la pseudonymisation se font sur l'appareil, le texte masqué est le seul destiné au LLM, et la réponse est restaurée sur l'appareil. La table de correspondance reste en mémoire et n'est jamais sérialisée par Écluse. Le journal enregistre des appels à Écluse, pas des envois au LLM (à valider par le responsable de traitement).

## Étude des principes fondamentaux

### 2.1 Finalités, fondement [R]

Case vide : au responsable de traitement.

### 2.1 Minimisation des données [E+T]

- Ce que le journal ne voit pas : ce qui n'est pas détecté part en clair. Les comptes ci-dessous sont des détections, pas un taux de couverture.
- Entités détectées par type (les comptes sont ceux des détections, pas des données présentes ; un compte inférieur à 5 est donné « moins de 5 ») :
  - iban : 6
  - nir : 12
  - nom : moins de 5
- Refus par code de motif :
  - pdf_image : 5

Les identifiants et les noms détectés sont remplacés par des pseudonymes avant l'envoi. Des généralisations (âge, lieu, pathologie) sont proposées mais ne sont appliquées que si l'application les demande ; les maladies rares ne sont masquées que si le catalogue est fourni. Un format non pris en charge est refusé avec un motif. Un fichier pris en charge peut n'être lu qu'en partie : en-têtes, commentaires et objets non lus (avertissement) ; texte d'une image sur une page PDF non lu (avertissement, sauf image atteinte seulement par un formulaire PDF) ; métadonnées, annotations et champs d'un PDF non lus ; page d'un PDF abîmé perdue sans avertissement (6 cas sur 1 500 copies abîmées) ; texte supprimé ou déplacé en suivi des modifications d'un .docx écarté sans avertissement (à valider par le responsable de traitement).

### 2.1 Qualité des données [T]

Aucun modèle n'écrit dans le texte d'origine : Écluse annote, il ne réécrit pas. Le texte masqué non modifié est restauré à l'identique : chaque écriture d'un nom reçoit son propre jeton ([NOM_1], [NOM_1.2]). Dans la réponse du LLM, une variante inventée, un jeton déformé ou un jeton d'un autre dossier ne sont pas toujours restaurés à l'identique. Limite de lecture : deux personnes de même patronyme peuvent recevoir des variantes d'un même numéro ; voir LIMITES.md, § 5.3 (à valider par le responsable de traitement).

### 2.1 Durées de conservation (traces, journaux) [E+R]

- Appels sur la période : 12.

Durée de conservation : case vide, au responsable de traitement.

### 2.2 Information, consentement, droits [R]

Case vide : au responsable de traitement.

### 2.2 Sous-traitance, transferts hors UE [R]

Case vide : au responsable de traitement.

## Étude des risques liés à la sécurité des données

### 3.1 Chiffrement [T]

Non fourni par Écluse : la table de correspondance ne quitte pas l'application et n'est pas écrite sur disque par Écluse. Le chiffrement du journal et des échanges relève de l'application (à valider par le responsable de traitement).

### 3.1 Pseudonymisation [E+T]

- Types détectés : iban, nir, nom.
- Moteur 1 : ecluse_core 0.1.0 [nir,iban] (depuis le 2026-10-25).
- Moteur 2 : ecluse_core 0.2.0 [nir,iban,nom] (depuis le 2026-10-25).
- Le moteur a changé 2 fois pendant la période : les détections avant et après ne sont pas comparables.

Écluse pseudonymise : les entités détectées sont remplacées par des étiquettes (par exemple [NOM_1] ; une même personne écrite de plusieurs façons garde le même numéro et un indice de variante, [NOM_1.2]) et la table de correspondance est gardée côté application. Le risque est réduit, il n'est pas annulé ; voir les limites connues ci-dessous (à valider par le responsable de traitement).

### 3.1 Cloisonnement [T]

Lorsque l'application utilise un état par dossier, il est effacé à la fermeture. Les tables sont séparées, mais un jeton recopié d'un autre dossier peut être restauré avec la valeur d'une autre personne, sans signal, sauf avec l'option numerotationDecalee (désactivée par défaut, protection probabiliste) (à valider par le responsable de traitement).

### 3.1 Traçabilité (journalisation) [E]

- Période couverte : 2026-10-25T16:59:00Z à 2026-10-26T03:59:00Z.
- Appels : 12 (une entrée du journal par appel, sans donnée personnelle).
- Seuls les appels journalisés sont comptés : sans journal branché, rien n'est tracé.
- Appels par opération :
  - ingest_refused : 5
  - redact : 7

### 3.1 Contrôle d'intégrité [E]

- Chaîne : intacte sur 12 appel(s) ; la troncature en fin de journal n'est pas détectée.

### 3.1 Autres mesures générales et organisationnelles [R]

Case vide : au responsable de traitement.

### 3.2 Accès illégitime à des données [T]

Écluse réduit ce qu'un accès au texte envoyé révèle, pour les seules données détectées (identifiants et noms masqués chez le fournisseur du LLM). Risque résiduel : la fuite résiduelle des détecteurs (leurs taux ont été mesurés sur des corpus synthétiques seulement et ne se transposent pas à des documents réels), les quasi-identifiants et les pathologies fréquentes restés en clair (à valider par le responsable de traitement).

### 3.2 Modification non désirée de données [T]

Le texte d'origine n'est jamais réécrit (annotation, pas réécriture) ; une restauration qui ne serait pas identique à l'original est signalée par un avertissement, que le journal n'enregistre pas ; un jeton d'un autre dossier n'est pas signalé par défaut (à valider par le responsable de traitement).

### 3.2 Disparition de données [R]

Case vide : au responsable de traitement.

## Compléments à la charge du responsable

### Plan d'action [T]

Relire avant envoi les textes en minuscules, en capitales ou en casse de phrase (détection moins fiable) ; fournir le catalogue des maladies rares ; brancher le journal d'audit ; décider des généralisations à appliquer (à valider par le responsable de traitement).

### Avis du DPO, des personnes concernées [R]

Case vide : au responsable de traitement.

### Validation formelle [R]

Case vide : au responsable de traitement.

## Limites connues

Reprises de LIMITES.md (version 3) ; le détail de LIMITES.md fait foi.

- Écluse réduit le risque, il ne l'annule pas : aucune garantie qu'une personne ne puisse plus être identifiée.
- Deux niveaux de confiance : un identifiant à clé de contrôle vérifiée (NIR, RPPS, IBAN) est une quasi-certitude ; un nom, une adresse ou un établissement est une estimation par heuristique.
- Non détectés : les IBAN hors espace SEPA, un BIC sans libellé ni IBAN voisin, les secrets sans préfixe reconnaissable ni libellé, les lieux isolés sans structure d'adresse.
- Les pathologies fréquentes restent en clair ; les maladies rares ne sont masquées que si l'application fournit le catalogue.
- Une maladie rare qu'Écluse ne rattache pas à une personne peut partir en clair, même avec le catalogue.
- Un nom de famille seul, sans civilité, peut rester en clair à sa première mention.
- Un PDF abîmé peut perdre une page sans avertissement.
- Texte dicté : une adresse ou une date de naissance dictée en toutes lettres reste en clair.
- Les tableurs et les présentations ne sont lus que si l'application les active ; leurs contenus masqués et les commentaires ne sont pas lus (ils sont signalés).
- Une généralisation (âge, lieu, pathologie) n'est appliquée que si l'application la demande, et elle est irréversible.
- Les images, les scans, les PDF-image et le manuscrit sont refusés explicitement ; les en-têtes, pieds de page, notes et commentaires des fichiers .docx et .odt ne sont pas lus.
- Refuser une détection dans l'aperçu envoie la valeur en clair.
- Le journal d'audit n'est pas une signature : une troncature en fin de journal n'est pas détectée ; sans journal branché, rien n'est tracé.
- Les taux de détection ont été mesurés sur des corpus synthétiques seulement ; ils ne se transposent pas à des documents réels.
