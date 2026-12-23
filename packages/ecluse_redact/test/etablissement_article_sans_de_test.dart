/// P2-936 : « Ehpad Les X », « CCAS La X », « C.H. L’X » sortaient en clair
/// faute de « de ». Noms de lieux fabriqués, aucune donnée réelle.
library;

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

void main() {
  group('le nom avec article est masqué avec son type', () {
    const formes = [
      'Ehpad Les Vaurimont',
      'Ehpad les Vaurimont',
      'ehpad La Brelogne',
      'Ehpad L’Ornancey',
      'CCAS Les Talignac',
      'CCAS La Brelogne',
      'C.H. Le Quersalin',
      'maison de santé Les Drupovel',
      'Maison de santé pluridisciplinaire La Brelogne',
      "résidence autonomie l'Ornancey",
    ];
    for (final forme in formes) {
      test(forme, () async {
        final texte = 'Courrier reçu du $forme ce jour.';
        final r = await Ecluse.redact(texte);
        final e = r.entities.single;
        expect(e.type, EntityType.etablissement);
        expect(texte.substring(e.start, e.end), forme);
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    }

    test('le nom ne traverse pas la fin de ligne', () async {
      const texte = 'Suivi au CCAS Les Vaurimont\nService des aînés.';
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, contains('\nService des aînés.'));
      expect(r.maskedText, isNot(contains('Vaurimont')));
    });
  });

  group('les emplois sans nom restent intacts', () {
    const temoins = [
      'Ehpad La Direction : réunion.',
      'CCAS Les Familles : réunion.',
      'Le C.H. Les Mercredis organise un atelier.',
      'À l’Ehpad le Dr a confirmé.',
      'Maison de santé La Coordination se réunit.',
      'Ehpad. Les familles sont invitées.',
      'Au CCAS la demande est instruite.',
      'Ehpad La\nBrelogne',
    ];
    for (final texte in temoins) {
      test(texte.replaceAll('\n', ' / '), () async {
        final r = await Ecluse.redact(texte);
        expect(r.maskedText, texte);
      });
    }
  });
}
