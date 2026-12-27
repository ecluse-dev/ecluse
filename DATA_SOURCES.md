# Sources des données embarquées

**État : toutes les sources identifiées, licence et dates lues sur les pages.**
Ce fichier recense les jeux de données publics dont des extraits sont versionnés
dans `packages/ecluse_reference/assets/`.

## Comment la vérification a été faite

- **DREES** : la page du jeu a été lue par le mainteneur, qui en a collé le
  contenu le 25 octobre 2026.
- **INSEE** : les pages ont été ouvertes par l'agent le 25 octobre 2026
  (`www.insee.fr`, joignable ; aucun contournement du proxy). Les dates ci-dessous
  sont celles **écrites sur chaque page**. Les fichiers cités ont ensuite été
  retéléchargés depuis ces pages et comparés aux assets versionnés (voir
  « Identification par le contenu »).
- Ce n'est **pas** la date de téléchargement d'origine des assets : celle-ci
  n'a jamais été enregistrée et reste irrécupérable. La seule date certaine
  est celle du commit qui ajoute les fichiers (28 juillet 2026, `248123a`).
  À noter désormais à chaque mise à jour des assets.

## Licence : ce qui est écrit, et où

Les quatre pages de jeu de l'INSEE **ne portent pas de mention de licence**
propre (relevé : aucune occurrence de « licence » dans leur contenu). La licence
vient de la page de l'INSEE « Mentions légales et crédits »
(`https://www.insee.fr/fr/information/2008466`, dernière mise à jour affichée :
13/04/2026), section « Propriété intellectuelle et liens » :

> Sauf mention contraire, les informations publiques diffusées sur ce site
> (données, bases de données, publications, fichiers téléchargeables) sont mises
> à disposition sous la Licence Ouverte / Open Licence version 2.0 (Etalab).
> Cette licence autorise la réutilisation libre, y compris à des fins
> commerciales, sous réserve de mentionner la source sous la forme « Source :
> Insee », de mentionner la date de dernière mise à jour des données lorsque
> celle-ci est connue et de ne pas altérer le sens des informations ou induire
> en erreur quant à leur interprétation.

Deux points à connaître :

1. C'est une déclaration **pour l'ensemble du site**, avec la réserve « Sauf
   mention contraire ». Aucune mention contraire n'a été vue sur les quatre
   pages de jeu, mais la licence n'y est pas répétée.
2. La page « Conditions générales de mise à disposition du public des produits
   d'information statistique » (`https://www.insee.fr/fr/information/2381855`,
   mise à jour affichée : 27/05/2019) dit, art. 2.1, que le droit de
   réutilisation est « concédé sans licence et sans paiement de redevances », sous
   la condition (art. 2.2) que les données « ne soient pas altérées » et que
   « leurs sources et la date de leur dernière mise à jour soient mentionnées ».
   Elle vise « l'acquéreur d'un produit de diffusion ». Elle est plus ancienne
   et sa caducité n'a pas pu être vérifiée ; les deux textes convergent
   sur les obligations (source, date, non-altération).

Corroboration secondaire, non décisive : l'API de data.gouv.fr donne pour la
fiche « Code officiel géographique »
(`https://www.data.gouv.fr/datasets/code-officiel-geographique-1`) l'identifiant
de licence `fr-lo` (Licence Ouverte), fiche modifiée le 9 septembre 2026.

Licence DREES : voir plus bas (lue sur la page du jeu).

## Table de provenance

| Fichier embarqué | Fichier brut (script) | Producteur | Page du jeu (URL exacte) | Fichier téléchargeable nommé sur la page | Date écrite sur la page | Licence |
|---|---|---|---|---|---|---|
| `geo_communes.csv.gz` (`COM;DEP;REG`, libellé) | `v_commune_2026__1_.csv` (le suffixe `__1_` vient du navigateur) | INSEE, Code officiel géographique au 1er janvier 2026, liste des communes | `https://www.insee.fr/fr/information/8740222` | `v_commune_2026.csv` (`/fr/statistiques/fichier/8740222/v_commune_2026.csv`) | « Dernière mise à jour le : 24/02/2026 » | Licence Ouverte v2.0 (Etalab), d'après les mentions légales du site (voir plus haut) |
| `geo_communes.csv.gz` (colonne `PMUN`) | `ensemble__1_.zip` → `donnees_communes.csv` | INSEE, populations légales 2023 (fichier d'ensemble) | `https://www.insee.fr/fr/statistiques/8680726` | `ensemble.zip` (`/fr/statistiques/fichier/8680726/ensemble.zip`) | « Paru le 18/12/2025 » (« Décembre 2025 ») | idem |
| `geo_hierarchie.json` | dérivé du COG ci-dessus et de la colonne `Région` de `donnees_communes.csv` | INSEE | les deux pages ci-dessus | idem | idem | idem |
| `packages/ecluse_redact/lib/src/heuristics/communes_nom_exact.dart` (261 noms de communes, P2-214) | dérivé de `geo_communes.csv.gz` (colonnes `NORM` et libellé) par `tools/build_communes_nom_exact.py` | INSEE | page du COG ci-dessus | idem | idem | idem |
| `packages/ecluse_redact/lib/src/heuristics/communes_grandes.dart` (58 noms de communes de 100 000 habitants et plus, ou sans population renseignée, P2-220, seuil relevé par P2-239) | dérivé de `geo_communes.csv.gz` (colonnes `PMUN` et `NORM`) par `tools/build_communes_grandes.py` | INSEE | page du COG ci-dessus | idem | idem | idem |
| `packages/ecluse_redact/lib/src/heuristics/communes_par_departement.dart` (34 874 clés de communes par département, P2-386) | dérivé de `geo_communes.csv.gz` par `tools/build_communes_par_departement.py` | INSEE | page du COG ci-dessus | idem | idem | idem |
| `packages/ecluse_redact/lib/src/heuristics/adresse_detector.dart` (deux listes écrites par le projet, croisées avec les noms de communes : `_etiquettesDeFormulaire`, `_motsDUsageHomonymes`) | croisement avec les clés du COG | INSEE | page du COG ci-dessus | idem | idem | idem |
| `packages/ecluse_redact/lib/src/heuristics/homonymes_patronymes.dart` (308 mots des listes du projet qui sont aussi des patronymes, P2-310, P2-316) | listes du projet croisées avec `patronymes_effectifs.tsv.gz` par `bench/listes_exclusion.py homonymes_dart` | INSEE, fichier des noms | `https://www.insee.fr/fr/statistiques/3536630` | idem que `patronymes_effectifs.tsv.gz` | « Paru le 22/05/2018 » | Licence Ouverte v2.0 (Etalab), « Source : Insee » |
| `packages/ecluse_reference/lib/src/prenoms_effectifs_integres.dart` (24 762 prénoms d'effectif cumulé 20 ou plus, P2-615 ; 18 636 prénoms de 5 à 19, sans effectif, P2-1466) | dérivé de `first_names_effectifs.tsv.gz` par `tools/generer_prenoms_integres.dart` | INSEE, fichier des prénoms | `https://www.insee.fr/fr/statistiques/8595130` | voir `first_names_effectifs.tsv.gz` | « Paru le 16/07/2026 » | idem |
| `age_pyramide.json` | `Population-2025.zip` → `3_Pop1janv_age.xlsx`, feuille `2026` | INSEE, « Données nationales - Population », tableau POP3 (population au 1er janvier par sexe et âge détaillé, France) | `https://www.insee.fr/fr/statistiques/8999013` | `3_Pop1janv_age.xlsx` (`/fr/statistiques/fichier/8999013/3_Pop1janv_age.xlsx`), aussi dans l'archive `irsocsd2025_pop.zip` | « Paru le 15/06/2026 » (« Juin 2026 ») | idem |
| `first_names.txt.gz` | `prenoms-2025-liste_csv.zip` → `prenoms-2025-liste.csv` | INSEE, fichier des prénoms, édition de juillet 2026 (naissances 1900-2025) | `https://www.insee.fr/fr/statistiques/8595130` | `prenoms-2025-liste_csv.zip` (`/fr/statistiques/fichier/8595130/prenoms-2025-liste_csv.zip`) | « Paru le 16/07/2026 » (« Juillet 2026 ») | idem |
| `first_names_effectifs.tsv.gz` (prénom normalisé, effectif cumulé 1900-2025) | `prenoms-2025.parquet`, lignes `niveau_geographique = FRANCE` (`tools/build_prenoms_effectifs.py`, P2-149) | INSEE, fichier des prénoms, édition de juillet 2026 (naissances 1900-2025), fichier « ensemble des données » | `https://www.insee.fr/fr/statistiques/8595130` | fichier Parquet de l'ensemble des données | « Paru le 16/07/2026 » (comme la liste ci-dessus) | idem |
| `patronymes_effectifs.tsv.gz` (nom normalisé, effectif cumulé 1891-2000) | `noms2008nat_txt.zip` → `noms2008nat_txt.txt` (`tools/build_patronymes_effectifs.py`, P2-249) ; SHA-256 du ZIP : `c8693ff69bed32621250f1fc06e71b686e72bba1dbd771055e431d305527cfba` | INSEE, fichier des noms, fichier national (noms attribués au moins 30 fois, naissances de 1891 à 2000) | `https://www.insee.fr/fr/statistiques/3536630` | `noms2008nat_txt.zip` (`/fr/statistiques/fichier/3536630/noms2008nat_txt.zip`) | « Paru le 22/05/2018 » (« Mai 2018 ») | Licence Ouverte v2.0 (Etalab), d'après les mentions légales du site (voir plus haut) ; « Source : Insee » |
| `rarity_medecins.json` | `Médecins_RPPS_2012-2026.xlsx` (feuille `Effectifs`) | DREES/OSAM, « La démographie des professionnels de santé depuis 2012 » (identifiant `la-demographie-des-professionnels-de-sante-depuis-2012`) ; pièce jointe `Médecins RPPS 2012-2026.xlsx` | `https://data.drees.solidarites-sante.gouv.fr/explore/dataset/la-demographie-des-professionnels-de-sante-depuis-2012/information/` | pièce jointe `Médecins RPPS 2012-2026.xlsx` | jeu modifié le 2 juillet 2026 à 11:38 | **Licence Ouverte v2.0 (Etalab)**, lue sur la page du jeu par le mainteneur (25 octobre 2026) ; lien : `https://www.etalab.gouv.fr/wp-content/uploads/2017/04/ETALAB-Licence-Ouverte-v2.0.pdf` |
| `rarity_professions.json` | `Pharmaciens_RPPS_2012-2026.xlsx`, `Chirurgiens-dentistes_RPPS_2012-2026.xlsx`, `Sages-femmes_RPPS_2012-2026.xlsx`, `Pédicures-podologues_RPPS_2018-2026.xlsx` | même jeu DREES/OSAM ; pièces jointes de mêmes noms (`Pharmaciens RPPS 2012-2026.xlsx`, `Chirurgiens-dentistes RPPS 2012-2026.xlsx`, `Sages-femmes RPPS 2012-2026.xlsx`, `Pédicures-podologues RPPS 2018-2026.xlsx`) : présentes dans la liste de la page | idem | idem | idem | idem |
| `reference_meta.json` | produit par le script | Écluse | sans objet | sans objet | sans objet | sans objet |

## Prénoms d'autres langues : liste écrite par le projet

`packages/ecluse_redact/lib/src/heuristics/prenoms_autres_langues.dart` (P2-1513, décision 359) : 208 prénoms écrits
par le projet, tirés de `agent/specs/P2-1323-candidats.json.txt` (liste rédigée de mémoire par un modèle, sans source
extérieure), réduits à ceux que la table de l'Insee ne retient pas au seuil 20. **Aucune donnée tierce** : ni
Wikidata, ni fichier de personnes. Aucune licence à citer.

## Identification par le contenu (trois cas qui étaient incertains)

Les fichiers ont été retéléchargés le 25 octobre 2026 depuis les pages ci-dessus
et passés dans la même logique que `tools/build_reference_assets.py` (script de
comparaison jetable, hors dépôt). Résultats :

- **Populations communales** : `ensemble.zip` de la page 8680726 contient
  `donnees_communes.csv`. Avec le COG `v_commune_2026.csv` : 34 875 communes
  (`TYPECOM=COM`), même ensemble de codes que `geo_communes.csv.gz`, **0 population
  `PMUN` différente, 0 libellé différent**. Identification confirmée.
- **Pyramide des âges** : la page 8331297 (candidate d'origine) est l'édition
  « au 1er janvier 2025 » (fichiers `estim-pop-*-1975-2025.xlsx`, par région et
  département, publiée le 14/01/2025) : **écartée**, elle ne contient pas de
  feuille 2026 ni de série nationale par âge. La bonne page est la 8999013
  (`3_Pop1janv_age.xlsx`, feuille `2026`, présente aussi dans
  `irsocsd2025_pop.zip`) : total 69 079 962, **identique année par année** à
  `age_pyramide.json`. Réserve : le nom `Population-2025.zip` utilisé par le script
  **n'apparaît pas** sur la page (qui propose `irsocsd2025_pop.zip`) ; l'identification
  repose sur le contenu, pas sur le nom. On ne peut pas dire si le fichier
  d'origine datait d'une édition antérieure à celle du 15/06/2026 ; la feuille 2026
  est la même.
- **Prénoms** : la page 8894961 (édition juillet 2025, naissances 1900-2024)
  propose `prenoms-2024-liste_csv.zip` : **écartée**, le script lit `prenoms-2025-…`.
  La page 8595130 (édition juillet 2026, naissances 1900-2025) propose
  `prenoms-2025-liste_csv.zip` : 154 977 prénoms normalisés, **identiques** à
  `first_names.txt.gz`. L'« 2025 » du script est l'année de naissance la plus
  récente, pas l'année d'édition.
- **Effectifs des prénoms (P2-149)** : la session ne peut pas joindre
  `www.insee.fr` ; le mainteneur a téléchargé le fichier Parquet de la page
  8595130 et l'a joint à la session le 10 novembre 2026. SHA-256 :
  `f78a41de5b4aa77af3f4ba2fbf29fcdf428250ae9a49a019fb61246269075070`. Contenu : colonnes `sexe`, `prenom`, `periode` (1900 à 2025, 126
  années), `niveau_geographique` (`FRANCE`, `REG`, `DEP`), `geographie`,
  `valeur`, `rang`. Seules les 724 645 lignes `FRANCE` sont lues (les niveaux
  régional et départemental répètent les mêmes naissances) : 87 644 320
  naissances, 43 398 prénoms normalisés de 3 caractères ou plus. Le nom du
  fichier sur la page n'a pas pu être vérifié par la session ; la page et
  l'édition sont celles qu'a indiquées le mainteneur.
- **COG** : 8740222, fichier `v_commune_2026.csv`, confirmé par le contrôle ci-dessus.

Ce contrôle prouve que les assets se **régénèrent à l'identique** depuis ces
fichiers ; il ne prouve pas que ce sont les fichiers téléchargés à l'origine.

## Page DREES : ce qui est établi

Lu par le mainteneur sur la page du jeu : producteur **DREES/OSAM**, licence
**Licence Ouverte v2.0 (Etalab)**, modifié le **2 juillet 2026 à 11:38**, thèmes
« Santé et Système de soins » ; les cinq fichiers que notre script lit figurent
parmi les pièces jointes de la page (les professions du jeu vont bien au-delà :
infirmières, kinésithérapeutes, professions ADELI…, dont nous n'utilisons
aucune). Le jeu est constitué de **tableaux agrégés** (effectifs au 1er janvier
par département et profession), produits par la DREES à partir d'une extraction
du RPPS ; aucune donnée individuelle n'est redistribuée.

## Mentions de source (appliquées)

Les licences exigent de citer la source et la date de mise à jour, sans suggérer
que le producteur cautionne la réutilisation. Les mentions sont dans `NOTICE`
(racine du dépôt) et, parce que la racine n'entre dans l'archive d'aucun paquet,
dans `packages/ecluse_reference/NOTICE` et `packages/ecluse_redact/NOTICE`
(P2-996) : « Source : Insee » avec la date de chaque jeu,
« Source : DREES » avec la date de modification, et l'indication que les fichiers
sont des **extraits transformés** (`tools/build_reference_assets.py` filtre,
normalise et agrège), d'autant que les deux textes INSEE posent la condition de
ne pas altérer le sens des données.

## Décision du mainteneur (25 octobre 2026)

Le mainteneur décide de **redistribuer ces extraits transformés dans le dépôt**.
Portée exacte de cette décision :

- le **code** reste sous Apache 2.0 (`LICENSE`) ; les **données** embarquées ne
  sont **pas relicenciées** : elles restent sous la Licence Ouverte v2.0 de leurs
  producteurs, ce que dit `NOTICE` ;
- les obligations de la Licence Ouverte sont tenues par `NOTICE` (source, date de
  mise à jour, extraits transformés) ; le texte intégral de la Licence Ouverte n'a
  pas été relu pour cette PR, seules les formulations citées plus haut l'ont été ;
- l'analyse de la condition de non-altération du sens des données est celle du
  mainteneur ; aucun avis juridique extérieur n'est joint ;
- la page INSEE de 2019 (conditions générales des produits de diffusion) est
  considérée comme ne s'appliquant pas à ces fichiers en libre téléchargement ;
  cette lecture n'a pas pu être vérifiée auprès de l'INSEE.

Reste ouvert : la date de téléchargement d'origine des assets, irrécupérable, à
enregistrer à la prochaine régénération.

`LIMITES.md` § 7 renvoie à ce fichier.

## Orphanet : nomenclature des maladies rares (CC BY 4.0)

| Fichier embarqué | Fichier brut (script) | Producteur | Page | Version | Licence |
|---|---|---|---|---|---|
| `patho_orphanet.tsv.gz` (`ORPHAcode`, catégorie, nom, mentions) | `Orphanet_Nomenclature_Pack_FR.zip` → `ORPHAnomenclature_fr_2026.xml`, `ORPHAlinearisation_fr_2026.xml` (`tools/build_orphanet_asset.py`) | Orphanet / INSERM, pack de nomenclature FR | `https://www.orphacode.org/pack-nomenclature/` | pack 2026, `ExtractionDate` 2026-06-23 | **CC BY 4.0**, lue dans la balise `<Licence>` de chaque XML et dans la notice PDF du pack ; conditions d'Orphadata lues sur `https://www.orphadata.com/legal-notice` (voir `agent/specs/P2-94.md` § 7) |

- **Vérification** : le mainteneur a téléchargé le pack et l'a joint à la
  session le 5 novembre 2026 (la session ne peut pas joindre le site).
  SHA-256 du ZIP : `809461ba5e085382e9256895b6ed58d907fc5feb749c104874267e88f10b0b5a`.
  Le script refuse un pack dont la licence n'est pas `CC-BY-4.0`.
- **Contenu** : 7 834 entités, 32 catégories ; 1 079 mentions courtes
  retirées (décision P2-113, `DECISIONS.md`). Les alignements CIM-10 et
  CIM-11 du pack ne sont **pas** utilisés.
- **Mise à jour** : pack annuel (juillet). Rejouer le script sur le nouveau
  ZIP ; la sortie est déterministe (gzip, `mtime` 0).

## Morphalou 3.1 (ATILF) — paquet optionnel `ecluse_lexique`, sous LGPL-LR

| Fichier versionné | Fichier source | Producteur | Page | Fichier | Version | Licence |
|---|---|---|---|---|---|---|
| `packages/ecluse_lexique/assets/formes_verbales.txt.gz` (511 245 formes fléchies de 14 760 verbes) | `Morphalou3.1_formatCSV_toutEnUn.zip` → `Morphalou3.1_CSV.csv` (`tools/build_formes_verbales.py`, P2-249) ; SHA-256 du ZIP : `4fc815cbf17aecdf1b47f6bbc263489a460fd8d11ae17e6b522336c72bd0e333` | ATILF (CNRS - Université de Lorraine), ORTOLANG | `https://www.ortolang.fr/market/item/morphalou/v3.1` | `/api/content/morphalou/5/Morphalou3.1_formatCSV_toutEnUn.zip` | Morphalou 3.1, version de juin 2016 publiée en 2023 (DOI 10.82270/morphalou/v3.1) | **LGPL-LR** (texte complet dans `packages/ecluse_lexique/LICENSE`) ; téléchargé le 21 novembre 2026 après acceptation de la charte ORTOLANG et de la licence par le mainteneur |

Ce fichier n'est **pas** sous Apache 2.0 : voir `packages/ecluse_lexique/README.md`.

