# Démo : limites et questions d'une référente RGPD (P2-1760)

À relire avant le rendez-vous, à garder sous la main pendant. Complète [SCENARIO-10-MIN.md](SCENARIO-10-MIN.md).
La page écrite pour la référente elle-même est [GUIDE-DPO.md](GUIDE-DPO.md).

**Écluse réduit le risque, il ne l'annule pas.** Chaque ligne renvoie à [`LIMITES.md`](../../LIMITES.md) ; en cas
d'écart, il fait foi. Les exemples sont inventés. Ceux qui disent « en clair » ou « masqué » ont été rejoués le
1er janvier 2027 par le serveur de la démo, en réponse simulée, pas à la main dans la page.

## Avant le rendez-vous : les fichiers

| Fichier | D'où il vient | Ce qu'il montre |
|---|---|---|
| `classeur_exemple.xlsx` (ou `.ods`) | dossier [`exemples/`](exemples/), deux personnes inventées | des colonnes lues, une partie masquée du classeur signalée, un zéro de tête perdu |
| `photo.png` | à fabriquer : image inventée, ou petit fichier renommé | le refus d'une image |

Les textes à coller (courrier, demande, cas d'un risque) sont dans le déroulé.

## Les limites à dire

Ne pas les réciter : en choisir deux ou trois selon la salle.

| Dit simplement | Dans `LIMITES.md` |
|---|---|
| C'est de la pseudonymisation, pas de l'anonymisation. Ce qui n'est pas détecté part en clair. | « Résumé : ce qu'Écluse ne fait pas » ; « Fuites résiduelles » |
| Un identifiant à clé de contrôle (NIR, IBAN) se vérifie ; un nom est une estimation. | « L'essentiel en dix lignes », point 1 |
| Un nom seul, sans « Madame » ni prénom, peut passer. On relit. | « Ce qu'Écluse ne détecte pas » |
| En cas de doute, Écluse masque, parfois à tort. | « L'essentiel en dix lignes », point 4 |
| Les pathologies fréquentes et les lieux isolés restent lisibles. | « L'essentiel en dix lignes », points 2 et 7 ; § 3 |
| Images, scans, PDF-image et manuscrit ne sont pas lus. Un fichier image est refusé ; une image dans une page de texte d'un PDF n'est pas lue. | « Ce qu'Écluse ne lit pas (formats) » ; § 4 |
| En-têtes, pieds de page, commentaires, métadonnées : pas lus. | § 4 |
| La restauration des noms n'a pas été mesurée avec une vraie IA. | « Restauration » |
| Le risque de ré-identification est une estimation. | § 7 |
| Les mesures viennent de textes inventés, jamais de vos documents. | « Ce qu'Écluse ne détecte pas » |

À ne **pas** dire : « conforme », « anonyme », « tout est masqué », « ça lit tout Excel », ni un taux présenté comme
valable sur de vrais documents.

## Questions probables

| Question | Réponse courte | Dans `LIMITES.md` |
|---|---|---|
| « Où vont mes données ? » | L'IA reçoit le texte masqué et la demande masquée. Avec une IA distante, ce texte quitte le poste. | « Résumé : ce qu'Écluse ne fait pas » ; § 6 |
| « Le point vert "local" garantit que rien ne sort ? » | Non : il repose sur l'adresse et le nom du modèle. | § 6, « Local » sur la molette |
| « Que garde Écluse ? » | La table qui relie étiquettes et vraies valeurs reste en mémoire, non chiffrée, et n'est pas conservée. | § 5.3 |
| « Plusieurs personnes sur le même poste ? » | Non : pas d'authentification, un utilisateur par poste. | § 6, « Poste partagé » |
| « Et un formulaire ? » | Pas toujours. « Ville : Besançon » suivi de « Tuteur : Drouvier » laisse « Drouvier » en clair. | « Libellés de rôle d'un formulaire » |
| « Les codes et mots de passe ? » | Seulement derrière certains libellés ou sous certaines formes. « Code PIN de Mme Le Goff : 4821 » est masqué ; « Son code PIN est le 4821 » et « Code secret de Mme Le Goff : 4821 » partent en clair. | § 2, « Codes de carte et codes PIN » |
| « Et les noms que je connais déjà ? » | « Personnes du service », dans la carte « Chez vous », les masque. Elle ne protège que les personnes de la liste, et peut masquer d'autres mots d'un fichier CSV. | « La liste dans la démo » |
| « Les dates et les communes ? » | Lisibles par défaut, sauf les dates de naissance reconnues. Deux options, incomplètes. | « Masquage étendu en option » (dates, communes) |
| « Et la dictée vocale ? » | Écluse ne reçoit pas d'audio. Un texte déjà transcrit n'est couvert qu'en partie, sans avertissement. | « Texte dicté » |
| « Un très long document ? » | Au-delà de 500 000 caractères, le texte est refusé en entier. Aucune durée promise en dessous. | « Texte dicté », puce « Un texte long sans nombre dicté » |
| « Le dossier de preuve est-il une pièce de conformité ? » | Non : des comptes par type, ni registre, ni attestation, ni analyse d'impact. | § 8, « Rapport d'activité pour le DPO » |
| « Peut-on s'en servir en production ? » | Pas sur la base de cette démo : jamais éprouvée sur de vrais documents, un seul utilisateur par poste. | « Résumé : ce qu'Écluse ne fait pas » ; § 6 |

Une question sans ligne ici : ne pas improviser. Dire « je ne sais pas, je vérifie et je reviens vers vous ».
