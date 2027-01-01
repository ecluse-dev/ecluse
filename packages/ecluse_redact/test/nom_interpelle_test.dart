// P2-1797 : un nom interpellé (« Durand, tu peux venir ? ») n'était pas lu,
// alors que le prénom l'était. Noms inventés.
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

Future<String> _masque(String t) async => (await Ecluse.redact(t)).maskedText;

void main() {
  group('nom interpellé : masqué', () {
    for (final nom in ['Julie', 'Durand', 'Vorlinet']) {
      for (final suite in [
        ', tu peux venir ?',
        ' tu peux rappeler ?',
        ', peux-tu signer ?',
        " c'est bon pour jeudi.",
      ]) {
        test('$nom$suite', () async {
          expect(await _masque('$nom$suite'), '[NOM_1]$suite');
        });
      }
    }
  });

  group('formes du corpus de P2-1781', () {
    for (final (texte, nom) in [
      ("Zélou c'est bon pour jeudi mais vois pour le planning stp", 'Zélou'),
      ('Nolwer tu as laissé tes chaussures au vestiaire.', 'Nolwer'),
      ('Gwen, peux-tu signer la feuille avant vendredi ?', 'Gwen'),
      ('Bonne nuit les filles, Tiph je te dois un café.', 'Tiph'),
      ('Bérion tu peux rappeler le labo ?', 'Bérion'),
    ]) {
      test(nom, () async => expect(await _masque(texte), isNot(contains(nom))));
    }
  });

  group('position et position des entités', () {
    test('après une phrase et à la ligne, au bon endroit', () async {
      const texte = 'Nuit calme. Vorlinet, tu peux venir ?\nBérion tu as vu ?';
      final r = await Ecluse.redact(texte);
      expect([for (final e in r.entities) texte.substring(e.start, e.end)],
          ['Vorlinet', 'Bérion']);
    });
  });

  group('ce qui reste lisible', () {
    for (final texte in [
      'Bon, tu peux venir ?',
      'Demain tu peux rappeler ?',
      'Sinon, peux-tu signer ?',
      "Nickel c'est bon pour jeudi.",
      "Parfait, c'est noté.",
      'Super, je te remercie.',
      'Ensuite tu peux partir.',
      "Planning c'est bon.",
      'Alors, tu viens ?',
      'Désolé, je te rappelle.',
      'Nuit calme, tu peux te reposer.',
      'IDE, tu peux venir ?',
      'Lundi tu peux venir ?',
      'Chambre 12, peux-tu passer ?',
    ]) {
      test(texte, () async => expect(await _masque(texte), texte));
    }
  });

  test('un Dossier ne reprend pas le nom interpellé dans la pièce suivante',
      () async {
    final dossier = Dossier();
    await Ecluse.redact('Vorlinet, tu peux venir ?', dossier: dossier);
    final r = await Ecluse.redact('Vorlinet dort.', dossier: dossier);
    dossier.fermer();
    expect(r.maskedText, 'Vorlinet dort.');
  });
}
