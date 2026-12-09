import 'package:ecluse_reference/ecluse_reference.dart';
import 'package:ecluse_reid/ecluse_reid.dart';
import 'package:test/test.dart';

/// Fonctions du médico-social et mesure de protection signalées comme indices
/// **non chiffrés** (P2-471, décision 89). Tous les textes sont synthétiques.
void main() {
  List<TypeIndiceMedicoSocial> types(String t) =>
      [for (final i in extraireIndicesMedicoSocial(t)) i.type];

  group('liste fermée de fonctions', () {
    test('chaque entrée est repérée, avec ses positions', () {
      const cas = [
        "moniteur d'atelier",
        "Monitrice d'atelier",
        'moniteur éducateur',
        'éducateur spécialisé',
        'Éducatrice spécialisée',
        'éducateur technique spécialisé',
        'référent éducatif',
        'référente éducative',
        'AES',
        'AMP',
        'mandataire judiciaire',
        'tuteur',
        'tutrice',
        'curateur',
        'curatrice',
      ];
      for (final f in cas) {
        final texte = 'Voir avec $f demain.';
        final r = extraireIndicesMedicoSocial(texte);
        expect(r, hasLength(1), reason: f);
        expect(r.single.type, TypeIndiceMedicoSocial.fonction, reason: f);
        expect(texte.substring(r.single.start, r.single.end), f, reason: f);
      }
    });

    test('apostrophe typographique, casse et NBSP tolérés', () {
      expect(types('Le MONITEUR D’ATELIER passe.'),
          [TypeIndiceMedicoSocial.fonction]);
      expect(types('un référent éducatif'), [TypeIndiceMedicoSocial.fonction]);
    });

    test('mot entier seulement', () {
      for (final t in [
        'Le tutorat est facultatif.',
        'Le AESOP est un conte.',
        'Les AMPoules sont prêtes.',
        'Un moniteur de ski est venu.',
        'Le curatif est un adjectif.',
        'aes et amp en minuscules',
      ]) {
        expect(types(t), isEmpty, reason: t);
      }
    });
  });

  group('mesure de protection', () {
    test('formes repérées', () {
      for (final t in [
        'La mesure de protection est en cours.',
        'Elle est sous tutelle.',
        'Mise sous curatelle renforcée.',
        'Une sauvegarde de justice a été prononcée.',
        'protection juridique des majeurs',
      ]) {
        expect(types(t), [TypeIndiceMedicoSocial.mesureProtection], reason: t);
      }
    });
  });

  test('témoins sans fonction : rien', () {
    for (final t in [
      'Mme Odile Verdier habite à Besançon.',
      'Réunion jeudi à 14 h.',
      '',
    ]) {
      expect(extraireIndicesMedicoSocial(t), isEmpty, reason: t);
    }
  });

  test('aucune valeur du texte dans toString', () {
    final i = extraireIndicesMedicoSocial("moniteur d'atelier").single;
    expect(i.toString(), isNot(contains('moniteur')));
    expect(i.toString(), isNot(contains('atelier')));
  });

  group('évaluation', () {
    late EcluseReference ref;
    setUpAll(() async {
      ref =
          EcluseReference(fileAssets(assetsDir: '../ecluse_reference/assets'));
      await ref.preload();
    });

    test(
        'un indice sans QI : statut aucunQi inchangé, indice rendu, non '
        'chiffré, dit explicitement', () {
      final ev = evaluateText(ref, "[NOM_4], moniteur d'atelier.");
      expect(ev.statut, EvaluationStatut.aucunQi);
      expect(ev.estimate, isNull);
      expect(ev.indicesNonChiffres.map((i) => i.type),
          [TypeIndiceMedicoSocial.fonction]);
      expect(ev.notes.join(' '), contains('non chiffré'));
      expect(ev.notes.first, honestyContract);
    });

    test('témoin sans fonction : évaluation identique à avant', () {
      final ev = evaluateText(ref, 'Mme [NOM_1], 12 ans.');
      expect(ev.indicesNonChiffres, isEmpty);
      expect(ev.notes.join(' '), isNot(contains('non chiffré')));
    });

    test('indice + QI chiffrés : estimation inchangée, indice en plus', () {
      const base = 'Un médecin généraliste à Besançon, 45 ans.';
      final sans = evaluateText(ref, base);
      final avec = evaluateText(ref, '$base Référent éducatif du foyer.');
      expect(avec.statut, sans.statut);
      expect(avec.estimate?.f, sans.estimate?.f);
      expect(avec.indicesNonChiffres, hasLength(1));
    });

    test('evaluateQis : aucun indice', () {
      final ev = evaluateQis(ref, const [Qi(QiType.age, '45')]);
      expect(ev.indicesNonChiffres, isEmpty);
    });
  });
}
