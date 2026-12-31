# Démo pour rendez-vous : déroulé et liste de vérification

Reprise de `agent/specs/P2-417.md` (§ 6) et des arbitrages de la décision 70.
Données synthétiques seulement. Public visé : une référente RGPD, devant un
écran.

## Déroulé de 5 minutes (phrases clés à adapter)

| Min | Étape | Phrase clé |
|---|---|---|
| 0:00 | Page vide, ligne « Référence chargée » | « Tout se passe sur cette machine ; seul le texte masqué part. » |
| 0:30 | Charger « Contrat de travail » (celui qui contient noms, NIR, RPPS, IBAN et un lieu pour le risque) | « Un document de travail, entièrement inventé. » |
| 1:00 | « Vérifier ce qui part », puis « Ouvrir la porte vers l'IA » sur le « Contrat de travail » | « D'abord je vois ce qui part ; ensuite seulement j'ouvre la porte. » |
| 1:45 | Panneau « Ce qui part vers l'IA » (sur le « Contrat de travail » : 18 éléments, aucun avertissement) | « Les noms et identifiants sont remplacés par des jetons. » |
| 2:30 | Réponse, puis texte restauré (« Contrat de travail ») | « L'IA n'a jamais eu les vrais noms ; vous retrouvez votre texte. » |
| 3:15 | Rejouer « Vérifier ce qui part » sur le « Contrat de travail », masquer un mot resté en clair | « On voit avant d'envoyer, et on peut masquer en plus. Un nom masqué reste masqué. » |
| 4:00 | Rapport de risque du « Contrat de travail » | « Une estimation, pas une garantie. » |
| 4:30 | Télécharger le récapitulatif AIPD (après le « Contrat de travail ») | « De la matière première pour votre analyse d'impact, à relire par vous. » |
| 5:00 | Dire une limite, spontanément | « Voici ce qu'Écluse ne fait pas » (liste ci-dessous) |

Angle : la **permission** d'utiliser l'IA, pas la conformité défensive ; ne pas
le dire comme une promesse de conformité.

## Ce qu'il ne faut pas promettre (sources : `LIMITES.md`)

1. « Anonyme » ou « conforme RGPD » : Écluse **pseudonymise** ; il réduit le
   risque, il ne l'annule pas. Ne jamais dire « anonymisation ».
2. « Tout est masqué » : un nom est une estimation ; un NIR à clé valide, une
   quasi-certitude. Les lieux isolés, le BIC, les IBAN non français, les mots de
   passe sans préfixe ne sont pas détectés ; les pathologies fréquentes restent
   en clair.
3. Un prénom **seul** n'est pas masqué par l'option des prénoms INSEE : elle
   rattrape un prénom suivi d'un patronyme.
4. Images, scans, PDF-image, manuscrit : **refusés**, pas lus.
5. Les taux (F1, etc.) viennent de corpus **synthétiques** : ne pas les citer
   comme performance sur de vrais documents.
6. L'export AIPD n'atteste rien et ne remplace ni registre ni analyse
   d'impact. Son seuil est abaissé à 1 pour la démo.
7. L'IA simulée n'est pas une IA : ne pas commenter sa réponse.
8. Décocher dans l'aperçu envoie la valeur en clair.
9. Ne jamais citer un nom de prospect, de structure ou d'entretien nominatif
   (au plus « entretien #N »).
10. « Ça lit aussi la dictée vocale » : non. Un texte dicté (chiffres écrits en
    lettres) n'est couvert qu'en partie, sans avertissement : NIR oui,
    téléphones rarement, dates de naissance et adresses non. Mesuré sur des
    textes fabriqués, pas sur de vraies transcriptions. Voir `LIMITES.md`,
    « Texte dicté ».
11. « Ça lit n'importe quelle taille » : non. Au-delà de 500 000 caractères, ou
    d'un texte de nombres dictés trop coûteux, la démo refuse le texte en
    entier et rien n'est envoyé. Word, Excel et LibreOffice ne sont lus que parce
    que la démo les active : par défaut Écluse lit le texte et le PDF.

## Liste de vérification (la veille, puis 5 minutes avant)

1. `git pull`, `melos bootstrap`, `melos run test` verts.
2. `dart run bin/serve.dart` : lire les lignes d'état (référence, prénoms,
   catalogue, risque, mode LLM).
3. Page : « Référence chargée » (sinon **ne pas montrer**).
4. Mode LLM : clé présente **ou** bandeau « MODE RÉPÉTITION » visible.
5. Charger chacun des trois documents médico-sociaux (« Compte rendu
   d'atelier », « Note de transmission », « Courrier à une famille »), envoyer :
   aucun « jeton non restauré » ni avertissement inattendu.
6. Charger le « Contrat de travail » et rejouer avec l'aperçu ; décocher un
   nom ; vérifier qu'un NIR est grisé. (La « Note de transmission » n'a pas de
   NIR : elle ne montre rien de grisé.)
7. Télécharger l'export, l'ouvrir : « session de démonstration », aucune valeur.
8. Réseau coupé, mode répétition : le parcours aboutit.
9. Fenêtre de navigation neuve : pas de texte résiduel, interrupteur d'aperçu
   désactivé.
10. Aucun autre onglet ni terminal n'expose une clé ou un `.env` pendant le
    partage d'écran.
