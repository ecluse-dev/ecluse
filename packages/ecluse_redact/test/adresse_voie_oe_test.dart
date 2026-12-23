import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// « œ » et « Œ » sont hors des classes de lettres du nom de voie : « 1 rue du
/// Sacré-Cœur » sortait « [ADRESSE_1]œur » (P2-971). Voies fabriquées.
void main() {
  const voies = [
    'rue du Sacré-Cœur',
    'rue des Sœurs',
    'rue Lebœuf',
    'avenue du Vœu',
    'chemin de la Sœur Marthe',
    'impasse Œillet',
    'boulevard Rœmer',
    'allée des Bœufs',
    'place du Chœur',
    'route de Vandœuvre',
  ];
  const numeros = ['1', '12 bis', '4', '27', '105'];
  const amorces = ['Il habite ', 'Adresse : ', 'Domicile au ', ''];

  for (final (forme, suite) in [
    ('avec code postal', ', 70000 Vesoul'),
    ('sans code postal', ''),
  ]) {
    test('200 voies à « œ » $forme : masquées en entier', () async {
      final restes = <String>[];
      var cas = 0;
      for (final voie in voies) {
        for (final numero in numeros) {
          for (final amorce in amorces) {
            cas++;
            final texte = '$amorce$numero $voie$suite.';
            final r = await Ecluse.redact(texte);
            expect(Ecluse.restore(r.maskedText, r.mapping), texte);
            if (r.maskedText != '$amorce[ADRESSE_1].') restes.add(r.maskedText);
          }
        }
      }
      expect(cas, 200);
      expect(restes, isEmpty, reason: restes.take(5).join(' | '));
    });
  }

  test('voie tout en capitales', () async {
    final r = await Ecluse.redact('1 RUE DU SACRÉ-CŒUR, 70000 VESOUL');
    expect(r.maskedText, '[ADRESSE_1]');
  });

  test('dossier de deux pièces : masqué et restauré', () async {
    final dossier = Dossier();
    const premiere = 'Il habite 1 rue du Sacré-Cœur, 70000 Vesoul.';
    const seconde = 'Visite au 1 rue du Sacré-Cœur lundi.';
    final un = await Ecluse.redact(premiere, dossier: dossier);
    final deux = await Ecluse.redact(seconde, dossier: dossier);
    expect(un.maskedText, 'Il habite [ADRESSE_1].');
    expect(deux.maskedText, isNot(contains('œur')));
    expect(dossier.restore(un.maskedText), premiere);
    expect(dossier.restore(deux.maskedText), seconde);
  });
}
