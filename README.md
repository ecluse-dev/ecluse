# Écluse — Utilisez l'IA sans dévoiler qui vous êtes

Aujourd'hui, pour se servir de l'intelligence artificielle, il faut se livrer. Chaque prompt envoyé à OpenAI, Anthropic ou Google est une confession : votre nom, vos clients, vos patients, vos doutes, vos questions les plus intimes partent vers des serveurs que vous ne contrôlez pas, vers des modèles qui apprennent, profilent, recoupent et classent.

L'IA est trop utile pour qu'on s'en passe. Mais elle ne devrait pas exiger qu'on se déshabille pour s'en servir.

Écluse rend à chacun le pouvoir d'utiliser cette puissance sans abandonner son identité. C'est un sas entre vous et les modèles : ce qui vous rend identifiable est retenu, le reste passe. La machine travaille sur un texte qui a perdu son pouvoir de vous désigner — et vous récupérez une réponse intacte, sans que rien de sensible n'ait jamais quitté votre infrastructure.

## Ne pas masquer des mots. Protéger une personne.

Les outils existants détectent des « données personnelles » : un nom ici, un email là. C'est nécessaire mais insuffisant. Car une personne n'est pas trahie seulement par son nom — elle l'est par un faisceau d'indices. « Le chef de service de pneumologie d'un petit hôpital de l'Est, spécialiste d'une pathologie rare » : aucun identifiant direct, et pourtant une seule personne au monde correspond.

Écluse raisonne sur ce pouvoir d'identification, pas seulement sur les entités isolées. Il détecte les identifiants français avec une rigueur que les outils génériques n'ont pas — NIR, RPPS, FINESS, IBAN, validés structurellement. Mais il va plus loin : une bibliothèque dédiée (`ecluse_reid`) sait généraliser un lieu trop précis, et estime, en rapport optionnel, à quel point une personne reste reconnaissable par la combinaison de sa profession, de son lieu et de son âge une fois le texte masqué. Ce rapport ne modifie jamais le texte envoyé ; la généralisation n'est pas appliquée automatiquement (voir `LIMITES.md` § 7). Il signale aussi les pathologies rattachées à une personne, dont les maladies rares (nomenclature Orphanet), sans prétendre chiffrer le risque qu'elles font courir : elles restent en clair tant que l'application ne choisit pas de les généraliser (`LIMITES.md` § 3).

Nous ne prétendons pas rendre la ré-identification impossible — personne ne le peut honnêtement. Nous la rendons difficile, coûteuse, et surtout *mesurable* : vous savez ce que vous exposez avant de l'exposer. Un exemple de ce que nous écrivons dans `LIMITES.md` : un prénom courant suivi d'un nom est masqué par défaut (sur 240 phrases fabriquées, 1 en clair contre 223 avant que l'option soit activée par défaut), un nom de famille seul devant « a demandé » l'est aussi (0 sur 80 contre 80 sur 80 avant), mais un nom de famille seul placé après son verbe (« …attendait Dupont au guichet ») part encore en clair (80 sur 80), et certaines pages PDF saines sont refusées avec un motif plutôt que lues. Chaque chiffre est mesuré sur des phrases inventées, par le chemin que reçoit le modèle, pas sur de vrais textes.

## Ce qu'Écluse fait que les filtres génériques gratuits ne font pas

Quatre points, chacun renvoie à une mesure ou à une limite écrite dans le dépôt. Aucun n'est une promesse de protection totale.

- **Des identifiants français vérifiés, pas seulement reconnus.** NIR (clé modulo 97), RPPS (Luhn), IBAN, FINESS, SIREN sont validés par leur calcul, ce qui écarte les suites de chiffres quelconques. Mesure : `bench/COMPARATIF.md`, 148 documents synthétiques écrits par le projet, graine 42 : sur les NIR, Écluse couvre 10 sur 10, Presidio par défaut 1 sur 10 ; sur les FINESS, 6 sur 6 contre 0 sur 6. Sur les noms, un modèle générique en français fait aussi bien (127 sur 127 pour spaCy seul) : l'écart est sur les identifiants, pas sur les noms. Ce corpus est celui sur lequel Écluse a été réglée : il dit ce qu'elle lit, pas ce qu'elle lira sur vos documents.
- **Une mesure publiée, avec son chemin.** Les chiffres d'état courant sont dans `bench/ETAT.md` et se rejouent (`bench/etat.sh`) ; chaque chiffre dit s'il mesure `Ecluse.redact` (ce que reçoit le LLM) ou le moteur seul. Les masquages à tort sont comptés aussi : sur le comparatif, 5 documents sur 12 sans donnée personnelle ont reçu un masque.
- **Une restauration.** `Ecluse.redact` rend un texte masqué et une table de correspondance qui reste chez vous ; `Ecluse.restore` remet les valeurs dans la réponse du modèle. Le banc signale toute restauration qui ne serait pas identique octet pour octet sur un document de son corpus ; les cas où elle est imparfaite sont décrits dans `LIMITES.md` (§ 5.3).
- **Une trace sans donnée.** Le journal d'audit chaîné (`ecluse_audit`) note les comptes par type d'entité, jamais une valeur ni un texte. Ce n'est pas une signature : `LIMITES.md` (§ 8) dit ce qu'il ne détecte pas, comme la troncature en fin de journal.

**À lire à côté de ces chiffres** : nos corpus habituels sont connus de nos détecteurs. Sur un corpus synthétique de noms et d'adresses écrit sans les connaître (400 documents, graine 42, `Ecluse.redact`, [rapport](agent/specs/P2-892.md), rejoué le 25 décembre 2026 sur `49375cf6`), un nom derrière une civilité ne fuit pas (0 %), un nom de famille seul reste en clair à 71,2 % ; toutes formes et adresses réunies, 22,1 % des caractères sensibles passent encore. Ce n'est pas une estimation de la fuite en usage réel.

Ce que cela ne dit pas : ce qui n'est pas lu reste en clair (`LIMITES.md`, « Fuites résiduelles »), les images et les manuscrits ne sont pas traités, Word et LibreOffice ne sont lus que sur option (par défaut : texte et PDF), un texte dicté n'est couvert qu'en partie et sans avertissement (`LIMITES.md`, « Texte dicté »), et pseudonymiser n'est pas anonymiser.

## Le sas, concrètement

Vos prompts entrent. Les portes se ferment. Les entités sensibles sont retenues dans la chambre ; les indices trop précis (lieu, âge, profession) sont signalés dans un rapport de risque optionnel, la généralisation restant à la charge de l'appelant. Le reste passe au modèle. La réponse revient, les éléments réversibles sont réinjectés localement, et seulement là les portes de sortie s'ouvrent. Le journal d'audit est chaîné et horodaté, et fournit la matière première de votre AIPD.

Un canal, deux portes, un niveau d'eau maîtrisé.

## Principes non négociables

Open source au cœur, licence Apache 2.0, pas d'open-core piégé. Hébergement EU pour le cloud managé, sans exception. Neutralité totale entre les providers — OpenAI, Anthropic, Mistral, Gemini, ou votre Llama auto-hébergé. Mobile-first, parce que la confidentialité ne s'arrête pas au backend. Audit-first, parce que prouver est aussi important que protéger.

## Le pari

Les LLM sont trop utiles pour qu'on s'en passe. Le RGPD est trop réel pour qu'on l'ignore. L'AI Act est trop précis pour qu'on improvise. Et le droit de se servir d'une machine sans se faire cataloguer par elle est trop important pour qu'on l'abandonne. Il faut une couche entre les deux. Quelqu'un va la construire. On préfère que ce soit fait depuis la France, avec une obsession métier née dans la santé — là où une fuite ne se mesure pas en amende mais en vies.

## Essayer aujourd'hui

Écluse n'est pas encore sur pub.dev : on l'installe depuis ce dépôt, par `git`. Depuis un dossier vide, avec Dart et git installés :

```bash
dart create -t console essai_ecluse
cd essai_ecluse
dart pub add ecluse_redact --git-url=https://github.com/ecluse-dev/ecluse.git --git-path=packages/ecluse_redact
```

Puis remplacez `bin/essai_ecluse.dart` par le [premier exemple](packages/ecluse_redact/README.md#usage) et lancez `dart run`. Le [mode d'emploi complet](packages/ecluse_redact/README.md#installation) dit comment fixer une version. C'est une bibliothèque en cours de construction : lisez `LIMITES.md` avant de lui confier un texte réel.

## Ce qui vient ensuite

SDK Dart et Python d'abord, JS/TS dans la foulée. Détecteur français complet : NIR, RPPS, FINESS, IBAN, plaques, adresses, identifiants hospitaliers. Modèle NER local embarquable. Généralisation géographique et score de ré-identification. Dashboard d'audit AIPD. Routage on-device/cloud automatique. Tout en construction publique sur GitHub.

Si vous construisez avec un LLM en Europe et savez que votre situation actuelle ne tiendra pas un audit : suivez le projet. Si vous êtes en santé, finance, juridique ou RH et voulez être design partner : écrivez-nous.

**Le sas est ouvert.**

— L'équipe Écluse
