# ecluse_redact

Pseudonymisation **réversible** pour [Écluse](https://github.com/ecluse-dev/ecluse) :
masque les entités personnelles d'un texte avant son envoi à un LLM, et
restaure les vraies valeurs dans la réponse — localement, sans que la
table de correspondance ne quitte jamais le processus.

## Installation

Le paquet n'est pas encore sur pub.dev : il s'installe depuis le dépôt, par
`git`. Depuis un dossier vide, avec git et Dart 3.6 ou plus récent (essayé
sous Linux avec 3.6.0 et 3.14.5, le 23 décembre 2026) :

```bash
dart create -t console essai_ecluse
cd essai_ecluse
dart pub add ecluse_redact --git-url=https://github.com/ecluse-dev/ecluse.git --git-path=packages/ecluse_redact
```

La dernière commande écrit ceci dans `pubspec.yaml`, et les paquets internes
dont `ecluse_redact` dépend viennent avec lui, du même dépôt :

```yaml
dependencies:
  ecluse_redact:
    git:
      url: https://github.com/ecluse-dev/ecluse.git
      path: packages/ecluse_redact
```

Sans `ref:`, c'est la branche `main` qui est prise, et elle change souvent.
`pubspec.lock` retient le commit obtenu ; pour le fixer dans `pubspec.yaml`,
ajoutez sous `path:` une ligne `ref:` suivie de son identifiant complet (ou
passez `--git-ref=…` à `dart pub add`).

Pour lire des fichiers avant de les masquer, `ecluse_ingest` s'installe de la
même façon, avec `packages/ecluse_ingest` comme chemin.

## Usage

Remplacez le contenu de `bin/essai_ecluse.dart` par ce programme, puis lancez
`dart run` :

```dart
import 'package:ecluse_redact/ecluse_redact.dart';

Future<void> main() async {
  final result = await Ecluse.redact('M. Jean Dupont, né le 1 janvier 1980.');
  print(result.maskedText); // [NOM_1], né le [DATE_NAISSANCE_1].

  // Ici, votre appel au LLM avec result.maskedText. Réponse simulée :
  final reponseDuLLM = 'Fiche de ${result.maskedText}';

  final finalText = Ecluse.restore(reponseDuLLM, result.mapping);
  print(finalText); // Fiche de M. Jean Dupont, né le 1 janvier 1980.
}
```

`result.entities` donne les entités détectées (type et confiance).

`result.mapping` est une `TableDeCorrespondance` (0.2.0, P2-193) : un
`print(result.mapping)` n'écrit que le nombre de jetons, jamais une valeur ;
`jsonEncode` la refuse ; `vider()` en efface le contenu. Elle n'est **pas
chiffrée** (rien n'est conservé hors de la mémoire du processus). Une table
construite à la main : `TableDeCorrespondance.depuis({'[NOM_1]': '…'})`.

## Texte refusé : trop de nombres dictés en lettres

`Ecluse.redact`, `Ecluse.detect` et `Apercu.propose` lèvent
`TexteTropLourdException` quand un texte contient trop de nombres écrits en
toutes lettres (« zéro six soixante… ») pour être vérifié en entier (P2-794).
Le texte **entier** est refusé : rien n'est masqué en partie, et le dossier et le
journal restent intacts. À attraper dans l'application, qui peut afficher
`TexteTropLourdException.message` (texte fixe, aucun extrait).

La limite compte le travail du moteur, pas le temps : le même texte donne le
même résultat sur toute machine. Elle n'est pas réglable. Elle est atteinte plus
tôt avec vos propres `detectors`, car chaque lecture est alors relue en entier.
Elle ne borne pas la longueur d'un texte sans nombre dicté : c'est à
l'application de le faire.

## Principe : aucun seuil de confiance ne filtre le masquage

`Ecluse.redact` masque **toute** entité détectée, quelle que soit sa
confiance — il n'y a pas de seuil filtrant dans cette version. En cas de
doute, on protège : un faux positif masqué dégrade un peu le texte envoyé
au LLM, mais un faux négatif non masqué est une fuite de donnée
personnelle. Un routage par seuil de confiance (ex. laisser passer en
clair les indices de faible confiance) est une décision produit qui
relève d'une phase ultérieure de la roadmap (routage on-device/cloud
selon la sensibilité), pas d'un comportement silencieux du moteur de
redaction.

## Détecteurs utilisés

Trois détecteurs à validation structurelle, réutilisés tels quels depuis
`ecluse_core` :

| Entité | Détecteur | Confiance |
|---|---|---|
| NIR | `NirDetector` | 1.0 |
| RPPS | `RppsDetector` | 0.9 |
| IBAN français | `IbanFrDetector` | 1.0 |

Cinq détecteurs **heuristiques de démonstration (v0)**, propres à ce
package :

| Entité | Détecteur | Méthode | Confiance |
|---|---|---|---|
| Nom de personne | `NameDetector` | civilité + mot capitalisé, ou prénom connu + mot capitalisé, ou prénom connu isolé | 0.9 / 0.6 / 0.5 |
| Date de naissance | `DateNaissanceDetector` | contexte (« né(e) le », « date de naissance », « DDN ») + date | 0.7 |
| Adresse postale | `AdresseDetector` | numéro + voie + code postal + commune | 0.7 |
| Téléphone FR | `TelephoneDetector` | motif `0X XX XX XX XX` ou `+33 X …` | 0.8 |
| Email | `EmailDetector` | motif standard `local@domaine.tld` | 0.85 |
| Établissement | `EtablissementDetector` | mot-clé du secteur médico-social (Foyer, Résidence, IME, ITEP, ESAT, EHPAD, MAS, FAM, Centre) + nom propre | 0.7 |

**⚠️ Ces six détecteurs sont une heuristique de démonstration, pas une
solution de production.** Contrairement aux détecteurs d'`ecluse_core`,
ils n'ont aucune clé de contrôle : ce sont des motifs textuels et une
liste de prénoms français courants (non exhaustive, voir
`lib/src/heuristics/french_first_names.dart`), pas une validation
structurelle. Ils seront remplacés en phase 2 par un modèle NER local
embarqué (voir `ROADMAP.md` à la racine du monorepo). Limite connue et
assumée dans cette version : deux mentions différentes de la même
personne (ex. « Mme Sophie Lambert » puis, plus loin, « Sophie ») ne
reçoivent pas le même jeton — seule une valeur textuelle strictement
identique garantit la cohérence du jeton. La résolution de coréférence
inter-mentions est un chantier de phase 2 (« pseudonymes cohérents »).

## Cohérence des jetons

Une même valeur détectée (chaîne strictement identique) reçoit toujours
le même jeton dans tout le texte, afin que le LLM garde le fil des
références. Le jeton est de la forme `[TYPE_N]` (`[NOM_1]`, `[NIR_1]`,
`[DATE_NAISSANCE_1]`, …), `N` étant l'ordre d'apparition dans le
document.

**Un jeton de nom porte la civilité (P2-343).** Pour une personne, le jeton
remplace la mention entière, **civilité de genre comprise** (« M. », « Mme »,
« Mlle », « Monsieur », « Madame », « Mademoiselle ») : « M. Jean Dupont »
devient `[NOM_1]`, et la table de correspondance garde « M. Jean Dupont ». Le
genre est un indice de ré-identification. Un **titre professionnel** (« Dr »,
« Pr », « Me », « Mgr », « Prof. ») reste en clair, hors du masque : « Dr Martin »
devient « Dr `[NOM_1]` ». Conséquence pour la restauration : une même personne
citée plus loin sans civilité (« Dupont ») reçoit le même numéro et une variante
(`[NOM_1.2]`) : chaque écriture est restaurée telle qu'elle était écrite, civilité
comprise (`LIMITES.md`, § 5.3).

## Restauration tolérante mais jamais approximative

`Ecluse.restore` tolère une déformation raisonnable du jeton par le LLM
(espaces superflus, casse différente) mais ne devine jamais une
correspondance floue : un jeton trop modifié (ex. chiffre différent)
n'est pas restauré, et reste tel quel dans le texte final plutôt que de
risquer une substitution erronée.

Jusqu'ici, rien ne permettait à l'appelant de savoir qu'un jeton attendu
n'avait pas été restauré : le texte final le contenait tel quel, sans
signal. `Ecluse.restoreAvecRapport` fait le même travail que
`Ecluse.restore` (même texte en sortie, `Ecluse.restore` est inchangé)
et rend en plus la liste des jetons de forme connue restés dans le texte
— un jeton sans ses crochets (le LLM les a retirés), un numéro que
`redact` n'a jamais émis (inventé), ou un libellé inattendu (traduit,
mal recopié) :

```dart
final (texteFinal, nonRestaures) =
    Ecluse.restoreAvecRapport(reponseDuLLM, result.mapping);
for (final jeton in nonRestaures) {
  print('jeton non restauré : $jeton'); // ex. « NOM_3 », jamais de valeur
}
```

Avec un `Dossier`, `dossier.restoreAvecRapport(reponseDuLLM)` fait de même
sur la table du dossier (P2-192) ; c'est ce qu'utilisent la démo et le sas.

Chaque entrée ne porte que le type et le numéro tels que vus dans le
texte (jamais la valeur réelle attendue à cet endroit, et jamais un
entier — un jeton inventé peut porter n'importe quoi). La recherche
hors crochets se limite aux libellés qu'`entityTypeLabel` émet
réellement (sans délimiteur, rien d'autre ne distingue un jeton
dépouillé d'un mot ordinaire) ; entre crochets, la forme `[<libellé>_<n>]`
suffit, y compris pour un libellé inconnu, pour couvrir le cas d'un
libellé traduit. Cette détection par forme reste approximative par
nature : un texte contenant par coïncidence un segment de cette forme,
sans lien avec Écluse, serait aussi signalé. Un jeton correctement
restauré — y compris `\[NOM_1]`, où la barre oblique est un séparateur
de chemin conservé à dessein (P2-72) — n'apparaît jamais dans la liste.

## Aperçu avec validation (bibliothèque seulement)

`Apercu` sépare la détection de l'application, pour qu'une interface puisse
montrer ce qui serait masqué et laisser l'utilisateur décider :

```dart
final proposition = await Apercu.propose(texte, dossier: dossier);
// proposition.entites : id, type, position, valeur, confiance, tier
final r = await Apercu.applique(
  proposition,
  DecisionApercu(refusees: {2}, ajouts: [AjoutManuel(10, 18, EntityType.nom)]),
  texteAEnvoyer: texte,
  dossier: dossier,
);
```

Sans refus ni ajout, le résultat est identique à `Ecluse.redact`. Garde-fous :
le texte envoyé doit être celui qui a été analysé ; une proposition est liée à
son dossier et refusée si ce dossier a masqué un autre document depuis ; un
secret ne peut ni être refusé ni ajouté ; refuser une entité à validation
structurelle exige `autoriserRefusStructurel`. **Refuser une détection envoie
la valeur en clair au tiers** (voir `LIMITES.md` § 6). Aucune interface n'est
fournie.
