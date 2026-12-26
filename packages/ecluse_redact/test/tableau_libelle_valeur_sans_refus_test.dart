import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1237 (décision 316) : des lignes « libellé : valeur » à virgules ne sont
/// pas un tableau, l'envoi n'est plus refusé. Tout est synthétique.
void main() {
  Future<String> masque(String t) async => (await Ecluse.redact(t)).maskedText;

  test('le texte de la fiche est traité, noms et date masqués', () async {
    final sortie = await masque('Client : Paul Drouvier, né le 27/07/1957\n'
        'Conjoint : Anne Vaurelec, avocate\n'
        'Forfait : 900 €, payé, soldé.');
    for (final secret in ['Drouvier', 'Vaurelec', '27/07/1957']) {
      expect(sortie, isNot(contains(secret)));
    }
    expect(sortie, contains('Forfait : 900 €, payé, soldé.'));
  });

  test('100 variantes : aucun refus, aucun nom en clair', () async {
    const prenoms = ['Paul', 'Anne', 'Julie', 'Marc', 'Sophie', 'Louis'];
    const noms = [
      'Drouvier', 'Vaurelec', 'Quorvaux', 'Brelard', 'Molvinet',
      'Tessandier', //
    ];
    const libelles = ['Client', 'Conjoint', 'Patient', 'Tuteur', 'Témoin'];
    const restes = [
      'Forfait : 900 €, payé, soldé.',
      'Honoraires : 1 200 €, acompte versé, solde dû.',
      'Audience : renvoyée, à fixer, sans date.',
      'Pièces : bail, quittances, constat.',
      '- Règlement : virement, reçu, classé.',
    ];
    final hasard = Random(42);
    T tire<T>(List<T> l) => l[hasard.nextInt(l.length)];
    for (var i = 0; i < 100; i++) {
      final a = tire(noms), b = tire(noms);
      final t = '${tire(libelles)} : ${tire(prenoms)} $a, né le 27/07/1957\n'
          '${tire(libelles)} : ${tire(prenoms)} $b, avocate\n'
          '${tire(restes)}';
      final sortie = await masque(t);
      expect(sortie, isNot(anyOf(contains(a), contains(b))), reason: t);
    }
  });

  test('un vrai tableau dont un rang est faux reste refusé', () async {
    for (final t in [
      'Nom,Prénom\nDrouvier,Paul\nVaurelec,Anne,infirmière',
      // L'en-tête porte un deux-points, les rangs non.
      'Liste : service, Nom\nAile nord, Drouvier\nAile sud, Vaurelec, Anne',
      // Un rang sans libellé suffit à garder le refus.
      'Client : Paul Drouvier, né le 27/07/1957\n'
          'Conjoint : Anne Vaurelec, avocate\n'
          'Quorvaux, Julie, présente',
    ]) {
      await expectLater(masque(t), throwsA(isA<TableauAmbiguException>()),
          reason: t);
    }
  });
}
