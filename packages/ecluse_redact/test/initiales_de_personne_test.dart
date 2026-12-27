import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1360 : les initiales d'une personne nommée ailleurs.
void main() {
  test('initiales d\'un nom lu dans le même texte, à leur position', () async {
    const texte = 'Présente : Olivia Le Gall.\nO.L.G. = salariée.';
    final r = await Ecluse.redact(texte);
    final debut = texte.indexOf('O.L.G.');
    expect(
        r.entities.any((e) => e.start == debut && e.end == debut + 6), isTrue);
    expect(r.maskedText, isNot(contains('O.L.G.')));
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
  });

  test('deux lettres, prénom composé et initiale accentuée', () async {
    for (final (nom, initiales) in [
      ('Karim Durand', 'K.D.'),
      ('Marie-Hélène Perrot', 'M.H.P.'),
      ('Élodie Martin', 'E.M.'),
    ]) {
      final r = await Ecluse.redact('Mme $nom est reçue. Visa : $initiales');
      expect(r.maskedText, isNot(contains(initiales)), reason: initiales);
    }
  });

  test('nom lu dans une pièce précédente du dossier', () async {
    final dossier = Dossier();
    await Ecluse.redact('Mme Olivia Le Gall est reçue.', dossier: dossier);
    final r = await Ecluse.redact('O.L.G. = salariée.', dossier: dossier);
    expect(r.maskedText, isNot(contains('O.L.G.')));
  });

  test('sigles sans personne correspondante : lisibles', () async {
    const texte = 'Mme Olivia Le Gall envoie son C.V. au service R.H. à 9 h '
        'A.M. ; voir les P.J. et la S.A.S.';
    final r = await Ecluse.redact(texte);
    for (final sigle in ['C.V.', 'R.H.', 'A.M.', 'P.J.', 'S.A.S.']) {
      expect(r.maskedText, contains(sigle));
    }
  });

  test('ordre différent ou suite plus longue : lisibles', () async {
    final r =
        await Ecluse.redact('Mme Olivia Le Gall. Codes G.L.O. et A.O.L.G.B.');
    expect(r.maskedText, contains('G.L.O.'));
    expect(r.maskedText, contains('A.O.L.G.B.'));
  });

  test('deux personnes côte à côte ne font pas un nom', () async {
    for (final (a, b, sigle) in [
      ('Rousseau', 'Hamel', 'R.H.'),
      ('Cordier', 'Vasseur', 'C.V.'),
    ]) {
      final r =
          await Ecluse.redact('Mme $a Mme $b\nLe service $sigle est prévenu.');
      expect(r.maskedText, contains(sigle), reason: sigle);
    }
  });
}
