import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Bornes des noms, côté « trop long » (P2-342, N1) : un verbe de consigne
/// à l'infinitif, en majuscule initiale parce qu'il ouvre la ligne (« Contacter
/// Mei-Ling Aubry »), n'est pas un nom. La règle bidirectionnelle (P2-70)
/// couvrait les deux voisins d'un prénom connu, faute de savoir lequel est le
/// patronyme, et masquait le verbe (40 cas du corpus adversarial, carte de
/// P2-341). Le prénom et le patronyme restent masqués dans tous les cas : seul
/// le verbe est rendu (principe 0).
///
/// Noms synthétiques, aucune donnée réelle.
void main() {
  group('le verbe de consigne n\'est plus masqué, le nom l\'est en entier', () {
    const cas = {
      'Contacter Mei-Ling Aubry au bureau.': 'Contacter [NOM_1] au bureau.',
      'Le dossier est incomplet.\nContacter Mei-Ling Aubry au 06 39 98 83 40.':
          'Le dossier est incomplet.\nContacter [NOM_1] au [TELEPHONE_1].',
      'Appeler Pierre Dupont demain.': 'Appeler [NOM_1] demain.',
      'Rappeler Marie Quenelle.': 'Rappeler [NOM_1].',
      'Prévenir Pierre Dupont.': 'Prévenir [NOM_1].',
    };
    for (final MapEntry(key: texte, value: attendu) in cas.entries) {
      test(texte, () async {
        final r = await Ecluse.redact(texte);
        expect(r.maskedText, attendu);
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    }
  });

  group('rien de moins masqué qu\'avant', () {
    test('le prénom et le patronyme restent masqués, quel que soit l\'ordre',
        () async {
      for (final texte in [
        'Contacter Pierre Dupont',
        'Contacter Dupont Pierre',
        'Appeler Pierre Dupont demain.',
      ]) {
        final r = await Ecluse.redact(texte);
        expect(r.maskedText, isNot(contains('Pierre')), reason: r.maskedText);
        expect(r.maskedText, isNot(contains('Dupont')), reason: r.maskedText);
      }
    });

    test('un mot capitalisé qui n\'est pas un verbe reste couvert (P2-70)',
        () async {
      for (final texte in [
        'Bilan Pierre Dupont',
        'Patient Pierre Dupont',
        'Merci Pierre Dupont',
      ]) {
        final r = await Ecluse.redact(texte);
        expect(r.maskedText, isNot(contains('Dupont')), reason: r.maskedText);
        expect(r.maskedText, isNot(contains('Pierre')), reason: r.maskedText);
      }
    });

    test('patronyme avant le prénom : le mot qui précède est un nom, couvert',
        () async {
      final r = await Ecluse.redact('Dupont Pierre est venu.');
      expect(r.maskedText, '[NOM_1] est venu.');
    });

    test('verbe en milieu de phrase : comportement d\'avant', () async {
      final r = await Ecluse.redact('Il faut appeler Pierre Dupont demain.');
      expect(r.maskedText, 'Il faut appeler [NOM_1] demain.');
    });
  });
}
