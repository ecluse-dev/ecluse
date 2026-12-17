import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-675 (famille F5 de P2-660) : un nom sans civilité derrière « dossier de »,
/// « à la demande de » ou « entretien avec », dont le prénom n'est pas dans la
/// liste des prénoms connus, restait en clair quand le texte n'a aucune capitale
/// ou aucune minuscule (« le dossier de yaroslav vasseur est incomplet »).
/// Textes synthétiques ; chemin mesuré : `Ecluse.redact` (ce que reçoit le LLM)
/// puis `restore`.
void main() {
  Future<RedactResult> masque(String t) => Ecluse.redact(t);

  group('deux mots derrière le contexte : masqués, toutes casses', () {
    for (final (texte, restes) in <(String, List<String>)>[
      (
        'le dossier de yaroslav vasseur est incomplet.',
        ['yaroslav', 'vasseur']
      ),
      (
        'LE DOSSIER DE SOULEYMANE AUBRY EST INCOMPLET.',
        ['SOULEYMANE', 'AUBRY']
      ),
      (
        'Le dossier de souleymane aubry est incomplet.',
        ['souleymane', 'aubry']
      ),
      (
        'à la demande de yaroslav vasseur, le suivi est transmis.',
        ['yaroslav', 'vasseur']
      ),
      ('entretien avec souleymane aubry hier matin.', ['souleymane', 'aubry']),
      (
        'bilan fait.\nle dossier de yaroslav vasseur est incomplet.\nmerci.',
        ['yaroslav', 'vasseur']
      ),
    ]) {
      test(texte.replaceAll('\n', '⏎'), () async {
        final r = await masque(texte);
        for (final reste in restes) {
          expect(r.maskedText, isNot(contains(reste)), reason: texte);
        }
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    }
  });

  group('rien de nouveau masqué quand le contexte ne suit pas un nom', () {
    for (final texte in [
      'le dossier de presse est prêt.',
      'le dossier de la patiente est complet.',
      'le dossier de sortie est signé.',
      'le dossier de est perdu.',
      'le dossier est complet, avec yaroslav a la porte.',
      'dossier de 12 pages.',
      // Compléments de dossier courants (liste `_motsDeDossier`).
      'le dossier de soins infirmiers est complet.',
      'le dossier de médecine interne est en cours.',
      'à la demande de famille proche, transmission faite.',
      // Casse ordinaire : une capitale hors début de phrase, la règle ne joue
      // pas (un nom y porte sa capitale).
      'Le dossier de presse prêt est parti à la Préfecture.',
    ]) {
      test(texte, () async {
        final r = await masque(texte);
        expect(r.entities.where((e) => e.type == EntityType.nom), isEmpty,
            reason: texte);
      });
    }
  });

  // Sonde de #1109 (décision 159) : un mot, puis un prénom connu et un
  // patronyme. Le nom entier ou rien : le couple prénom + patronyme que lisait
  // la base reste lu, jamais le mot et le prénom masqués avec le patronyme en
  // clair. Noms inventés.
  group('mot + prénom connu + patronyme : le patronyme est masqué', () {
    for (final (texte, nom, motEnClair) in <(String, String, String)>[
      (
        'le dossier de presse julien chevrier est noté.',
        'julien chevrier',
        'presse'
      ),
      (
        'le dossier de tuteur julien chevrier est noté.',
        'julien chevrier',
        'tuteur'
      ),
      (
        'Le dossier de tuteur julien chevrier est noté.',
        'julien chevrier',
        'tuteur'
      ),
      (
        'le dossier de kervadec julien chevrier est noté.',
        'julien chevrier',
        'kervadec'
      ),
      (
        'le dossier de presse jean-pierre martin est noté.',
        'jean-pierre martin',
        'presse'
      ),
      (
        'le dossier de presse nathalie dupuis-kervadec est noté.',
        'nathalie dupuis-kervadec',
        'presse'
      ),
      (
        'le dossier de presse\u00a0julien chevrier est noté.',
        'julien chevrier',
        'presse'
      ),
      (
        'à la demande de tuteur marie-claire aubry, transmis.',
        'marie-claire aubry',
        'tuteur'
      ),
      (
        'à la demande de mère julien chevrier, transmis.',
        'julien chevrier',
        'mère'
      ),
      ('à la demande de soeur anne martin, visite.', 'anne martin', 'soeur'),
      (
        'le dossier de mère jeanne vasseur est complet.',
        'jeanne vasseur',
        'mère'
      ),
      (
        'le dossier de frère louis quertaz est complet.',
        'louis quertaz',
        'frère'
      ),
      (
        'le dossier de cousin paul durand, 25000 besançon.',
        'paul durand',
        'cousin'
      ),
      (
        'le dossier de quertaz jean pierre est complet.',
        'jean pierre',
        'quertaz'
      ),
      (
        'le dossier de vasseur nicolas antoine est complet.',
        'nicolas antoine',
        'vasseur'
      ),
      ('entretien avec tuteur julien chevrier demain.', 'julien chevrier', ''),
      ('LE DOSSIER DE TUTEUR JULIEN CHEVRIER EST NOTÉ.', 'JULIEN CHEVRIER', ''),
    ]) {
      test(texte, () async {
        final r = await masque(texte);
        final noms = r.entities
            .where((e) => e.type == EntityType.nom)
            .map((e) => e.value)
            .toList();
        // Tout le nom est masqué, rien n'en reste en clair.
        for (final mot in nom.split(RegExp(r'[ -]'))) {
          expect(r.maskedText, isNot(contains(mot)), reason: texte);
        }
        // Jamais un nom à moitié : aucune entité ne coupe le couple.
        expect(
            noms.any((v) =>
                v.contains(nom.split(' ').first) &&
                !v.contains(nom.split(' ').last)),
            isFalse,
            reason: texte);
        if (motEnClair.isNotEmpty) {
          expect(r.maskedText, contains(motEnClair), reason: texte);
        }
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    }
  });

  // Faux positifs de la sonde de #1109 : mots d'usage, jours et mois, sigles,
  // étiquettes de formulaire suivies de leur donnée, lieux.
  group('compléments de dossier, sigles, étiquettes : rien de masqué en nom',
      () {
    for (final texte in [
      'le dossier de presse complet est parti.',
      'le dossier de candidature stage est prêt.',
      'le dossier de candidature retenue est classé.',
      'entretien avec psychologue référent demain.',
      'à la demande de service social, transmis.',
      'entretien avec service juridique prévu.',
      'le dossier de prise charge est prêt.',
      'entretien avec infirmière coordinatrice demain.',
      'le dossier de subvention annuelle est prêt.',
      'le dossier de financement région validé.',
      'entretien avec cadre supérieur demain.',
      'à la demande de conseil départemental, transmis.',
      'le dossier de retraite complémentaire est prêt.',
      'le dossier de patient anonyme ouvert.',
      'entretien avec lundi prochain prévu.',
      'entretien avec jeudi après-midi prévu.',
      'le dossier de janvier dernier est clos.',
      'le dossier de mars prochain est ouvert.',
      'le dossier de mdph complet est prêt.',
      'le dossier de caf mensuel est prêt.',
      'le dossier de rsa socle est prêt.',
      'le dossier de cpam primaire est prêt.',
      'entretien avec cmp adulte demain.',
      'entretien avec spip local demain.',
      'LE DOSSIER DE MDPH COMPLET EST PRÊT.',
      'LE DOSSIER DE JANVIER DERNIER EST CLOS.',
      'le dossier de besançon nord est prêt.',
      'le dossier de montbéliard centre est prêt.',
      'entretien avec vesoul agglomération demain.',
      'entretien avec héricourt mairie demain.',
      'entretien avec gray canton demain.',
      'à la demande de dole sud, transmis.',
      'entretien avec luxeuil thermes demain.',
      'entretien avec service tutelles demain.',
    ]) {
      test(texte, () async {
        final r = await masque(texte);
        expect(r.entities.where((e) => e.type == EntityType.nom), isEmpty,
            reason: texte);
      });
    }

    for (final texte in [
      'entretien avec tel portable 06 12 34 56 78 noté.',
      'le dossier de code postal 25000 est prêt.',
      'le dossier de date naissance 12/03/1980 est prêt.',
      'le dossier de adresse mail ilario.k@exemple.test est prêt.',
      'le dossier de nir patient 1 80 03 25 056 012 est prêt.',
      'le dossier de nom naissance est prêt.',
    ]) {
      test('étiquette : $texte', () async {
        final r = await masque(texte);
        expect(r.entities.where((e) => e.type == EntityType.nom), isEmpty,
            reason: texte);
      });
    }
  });
}
