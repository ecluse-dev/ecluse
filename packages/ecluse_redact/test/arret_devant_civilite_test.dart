import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1752 : le nom derrière une civilité, collé à une adresse ou à un
/// établissement, est appris par le `Dossier`. Données inventées.
void main() {
  Future<(String, String)> deuxPieces(String texte, String suite) async {
    final dossier = Dossier();
    final r = await Ecluse.redact(texte, dossier: dossier);
    final r2 = await Ecluse.redact(suite, dossier: dossier);
    dossier.fermer();
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return (r.maskedText, r2.maskedText);
  }

  group('le nom derrière une civilité est appris', () {
    for (final texte in [
      'vu au 12 rue des Lilas Mme Talnedon.',
      'vu au 12B rue des Lilas Mme Talnedon.',
      'vu au 12 rue des Lilas MME TALNEDON.',
      'vu au EHPAD Les Tilleuls Mme Talnedon.',
      'vu au Foyer Saint-Michel Monsieur Talnedon Paul.',
      'vu au 12 rue des Lilas Mme Talnedon, 25000 Besançon.',
      'vu au 12 rue des Lilas Mme Talnedon\n25000 Besançon',
      '12 RUE DES LILAS MME TALNEDON 25000 BESANCON',
    ]) {
      test(texte.replaceAll('\n', '⏎'), () async {
        final (masque, suite) =
            await deuxPieces(texte, 'Appeler Talnedon demain.');
        expect(masque.toUpperCase(), isNot(contains('TALNEDON')));
        expect(masque.toUpperCase(), isNot(contains('BESAN')));
        expect(masque.toUpperCase(), isNot(contains('LILAS')));
        expect(suite, isNot(contains('Talnedon')));
      });
    }

    // P2-1884 : l'union ne raccourcit rien, la pièce garde sa sortie.
    test('la pièce masque comme avant, le dossier apprend en plus', () async {
      final (masque, suite) = await deuxPieces(
          'vu au 12 rue des Lilas Mme Talnedon.', 'Talnedon rappelle.');
      expect(masque, 'vu au [ADRESSE_1].');
      expect(suite, '[NOM_1] rappelle.');
    });
  });

  test('« Dr » hors du nom reste masqué avec l’établissement', () async {
    final (masque, _) =
        await deuxPieces('vu au EHPAD Les Tilleuls Dr Vauvallin.', 'Rien.');
    expect(masque, isNot(contains('Dr')));
    expect(masque, isNot(contains('Vauvallin')));
  });

  group('la civilité qui fait partie du nom ne coupe rien', () {
    for (final (texte, attendu) in [
      ('12 rue Dr Roux, 25000 Besançon', '[ADRESSE_1]'),
      ('3 rue Me Talnedon', '[ADRESSE_1]'),
      ('EHPAD Mme de Sévigné', '[ETABLISSEMENT_1]'),
      ('Résidence Les Jardins de Mme de Sévigné', '[ETABLISSEMENT_1]'),
      ('Centre Hospitalier Dr Schaffner', '[ETABLISSEMENT_1]'),
    ]) {
      test(texte, () async {
        expect((await Ecluse.redact(texte)).maskedText, attendu);
      });
    }
  });

  // Sonde : « M » sans point et « NOM, Prénom », le patronyme repartait en clair.
  group('« M » sans point devant « NOM, Prénom »', () {
    for (final texte in [
      'vu au 12 rue des Lilas\tM Talnedon, Jean-Pierre bât B',
      '12 bis avenue Victor Hugo\tM Blanc, Marie ce matin',
      '12 bis avenue Victor Hugo\tM\tTalnedon, Paul né le 03/02/1951',
      '12 bis avenue Victor Hugo M\tVauvallin, Marie ou Zelgaf',
      'FAM Les Acacias M Petit, Paul bât B',
      'Hôpital Nord M\u00a0Garde, Jean-Pierre né le 03/02/1951',
    ]) {
      test(texte, () async {
        final r = await Ecluse.redact(texte);
        for (final nom in [
          'Talnedon',
          'Blanc',
          'Vauvallin',
          'Petit',
          'Garde'
        ]) {
          expect(r.maskedText, isNot(contains(nom)));
        }
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    }
  });

  test('une initiale devant un courriel collé au nom reste masquée', () async {
    const texte = 'EHPAD Les Tilleuls Pr C. Brisemotte-lucie-\n'
        'brisemotte@example.com.';
    final r = await Ecluse.redact(texte);
    expect(r.maskedText, isNot(contains('C.')));
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
  });

  test('un nom collé devant l’établissement reste appris (sonde)', () async {
    for (final (piece, nom) in [
      ('VAUVALLIN Claude CHU de Besançon Mr Garde', 'Vauvallin'),
      ('Vauvallin Claude IME de Morez Dr Roux', 'Vauvallin'),
      ('DE KERVAN Paul\tLycée Pergaud Mr Roux', 'Kervan'),
      (
        'VAUVALLIN Claude\tCHU de Besançon Mr\tGarde, FRANCE bât C apt 12',
        'Vauvallin'
      ),
      ('VAUVALLIN Claude MAS de Saône Mme Zelgof', 'Vauvallin'),
      ('VAUVALLIN Claude\tClinique Saint-Vincent Dr Zelgof', 'Vauvallin'),
    ]) {
      final dossier = Dossier();
      await Ecluse.redact(piece, dossier: dossier);
      final suite = await Ecluse.redact('Revoir $nom.', dossier: dossier);
      expect(suite.maskedText, isNot(contains(nom)), reason: piece);
      dossier.fermer();
    }
  });
}
