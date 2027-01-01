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

Sortie :

```text
[NOM_1], né le [DATE_NAISSANCE_1].
Fiche de M. Jean Dupont, né le 1 janvier 1980.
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

La liste exacte est `Ecluse.defaultDetectors` ; `Ecluse.descriptionMoteur()`
la décrit. La confiance de chaque détection est dans `result.entities`.

Détecteurs à validation structurelle ou de format, repris d'`ecluse_core` :

| Entité | Détecteur |
|---|---|
| NIR | `NirDetector` |
| RPPS | `RppsDetector` |
| IBAN | `IbanDetector` |
| INS | `InsDetector` |
| FINESS | `FinessDetector` |
| ADELI | `AdeliDetector` |
| Secret (clé d'API, jeton) | `SecretDetector` |

Détecteurs **heuristiques de démonstration (v0)**, propres à ce paquet :

| Entité | Détecteur | Indices lus |
|---|---|---|
| Nom de personne | `NameDetector`, `NomMinusculesDetector`, `InitialeLibelleDetector` | civilité, titre, étiquette, prénom connu, forme du texte |
| Date de naissance | `DateNaissanceDetector` | contexte (« né(e) le », « date de naissance », « DDN ») et date |
| Adresse postale | `AdresseDetector` | numéro, voie, code postal, commune |
| Téléphone | `TelephoneDetector` | forme d'un numéro |
| Courriel | `EmailDetector` | forme `local@domaine.tld` |
| Établissement | `EtablissementDetector` | type de structure (Foyer, IME, EHPAD, Centre…) suivi d'un nom |
| Identifiant à libellé | `IdentifiantDetector` | libellé suivi d'un identifiant |

`MinusculesRecapitaliseDetector` relit en plus les adresses et les
établissements écrits en minuscules.

**⚠️ Les détecteurs de ce paquet sont une heuristique de démonstration, pas une
solution de production.** Contrairement à ceux d'`ecluse_core` qui vérifient
une clé, ils n'ont aucun contrôle : ce sont des motifs textuels et des listes,
dont une de prénoms (non exhaustive, voir
`lib/src/heuristics/french_first_names.dart`). Un remplacement par un modèle NER
local est prévu (voir `ROADMAP.md` à la racine du monorepo).

## Cohérence des jetons

Une même valeur détectée (chaîne strictement identique) reçoit toujours
le même jeton dans tout le texte, afin que le LLM garde le fil des
références. Une autre écriture d'un même nom peut recevoir le même numéro avec
une variante (`[NOM_1]`, `[NOM_1.2]`), mais ce rapprochement n'est pas garanti :
il n'y a pas de résolution de coréférence. Le jeton est de la forme `[TYPE_N]` (`[NOM_1]`, `[NIR_1]`,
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
import 'package:ecluse_redact/ecluse_redact.dart';

Future<void> main() async {
  final result = await Ecluse.redact('M. Jean Dupont, né le 1 janvier 1980.');

  // Réponse simulée : un jeton intact, un sans crochets, un inventé.
  const reponseDuLLM = 'Fiche de [NOM_1], voir NOM_1 et [NOM_3].';
  final (texteFinal, nonRestaures) =
      Ecluse.restoreAvecRapport(reponseDuLLM, result.mapping);
  print(texteFinal);
  for (final jeton in nonRestaures) {
    print('jeton non restauré : $jeton'); // jamais de valeur
  }
}
```

Sortie :

```text
Fiche de M. Jean Dupont, voir NOM_1 et [NOM_3].
jeton non restauré : NOM_3
jeton non restauré : NOM_1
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

**La restauration remplace du texte brut.** Elle n'échappe rien : l'échappement
JSON, CSV ou HTML revient à l'intégrateur. Une valeur qui porte un guillemet,
une barre oblique inverse ou un saut de ligne peut casser une réponse
structurée. Quand la réponse entière était un JSON valide et ne l'est plus,
`restoreAvecRapport` ajoute `JetonNonRestaure.reponseJsonInvalide` à sa liste ;
le texte rendu ne change pas.

## Aperçu avec validation (bibliothèque seulement)

`Apercu` sépare la détection de l'application, pour qu'une interface puisse
montrer ce qui serait masqué et laisser l'utilisateur décider :

```dart
// `EntityType` vient d'`ecluse_core`, installé avec `ecluse_redact`.
import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart' show EntityType;
import 'package:ecluse_redact/ecluse_redact.dart';

Future<void> main() async {
  const texte = 'Mme Sophie Lambert, 06 12 34 56 78, salle Tilleul.';
  // Numérotation décalée : les jetons de ce dossier ne partent pas de 1, et
  // la réponse venue d'un autre dossier n'est pas restaurée avec ses valeurs
  // (voir « Numérotation décalée » plus bas).
  final dossier = Dossier(numerotationDecalee: Random.secure());

  final proposition = await Apercu.propose(texte, dossier: dossier);
  for (final e in proposition.entites) {
    print('${e.id} ${e.type.name} : ${e.valeur}');
  }

  // L'utilisateur laisse le téléphone en clair et masque un mot de plus.
  final debut = texte.indexOf('Tilleul');
  final r = await Apercu.applique(
    proposition,
    DecisionApercu(
      refusees: {1},
      ajouts: [
        AjoutManuel(debut, debut + 'Tilleul'.length, EntityType.etablissement),
      ],
    ),
    texteAEnvoyer: texte,
    dossier: dossier,
  );
  // Le numéro change à chaque exécution : remplacé ici par « n » à l'affichage.
  print(r.maskedText.replaceAll(RegExp(r'_[0-9]+\]'), '_n]'));
  dossier.fermer();
}
```

Sortie :

```text
0 nom : Mme Sophie Lambert
1 telephone : 06 12 34 56 78
[NOM_n], 06 12 34 56 78, salle [ETABLISSEMENT_n].
```

Sans refus ni ajout, le résultat est identique à `Ecluse.redact`. Garde-fous :
le texte envoyé doit être celui qui a été analysé ; une proposition est liée à
son dossier et refusée si ce dossier a masqué un autre document depuis ; un
secret ne peut ni être refusé ni ajouté ; refuser une entité à validation
structurelle exige `autoriserRefusStructurel`. **Refuser une détection envoie
la valeur en clair au tiers** (voir `LIMITES.md` § 6). Aucune interface n'est
fournie.

## Numérotation décalée d'un dossier

Sans option, chaque `Dossier` numérote à partir de 1. Deux dossiers émettent
alors les mêmes jetons : une réponse venue de l'un, restaurée dans l'autre,
reçoit **la valeur d'une autre personne, sans signal**. Créez donc un dossier
avec `Dossier(numerotationDecalee: Random.secure())` (`import 'dart:math';`) :
les numéros partent d'un nombre tiré au hasard (`[NOM_4817]`), et le jeton d'un
autre dossier est le plus souvent laissé tel quel et signalé par
`restoreAvecRapport`. La protection est **probabiliste**, pas une garantie.

L'option n'est pas activée par défaut : la bibliothèque ne tire aucun aléa
d'elle-même. Avec elle, un dossier accepte au plus **999 identités distinctes
par type** ; au-delà, le masquage lève `NumerotationEpuiseeException`, à
attraper dans l'application (rien n'est à envoyer ; ouvrez un nouveau dossier).
`Ecluse.redact` sans dossier repart de 1 à chaque appel et n'a pas l'option : ne
restaurez une réponse qu'avec la table de son propre envoi.
