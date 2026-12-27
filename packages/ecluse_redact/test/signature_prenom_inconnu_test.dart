import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1466 : « Prénom Nom » à prénom d'effectif Insee 5 à 19, seul sur sa
/// ligne. Personnes inventées.
void main() {
  bool couvert(Iterable<(int, int)> empans, int debut, int fin) {
    for (var i = debut; i < fin; i++) {
      if (!empans.any((e) => e.$1 <= i && i < e.$2)) return false;
    }
    return true;
  }

  Future<void> masque(String avant, String apres) async {
    final texte = '${avant}Maelanh Quorvaux$apres';
    final r = await Ecluse.redact(texte);
    final empans = [for (final e in r.entities) (e.start, e.end)];
    expect(couvert(empans, avant.length, avant.length + 7), isTrue,
        reason: texte);
    expect(couvert(empans, avant.length + 8, avant.length + 16), isTrue,
        reason: texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
  }

  test('au-dessus d’un téléphone', () async {
    for (final avant in ['', '--\n', 'Merci de votre retour.\n\n']) {
      await masque(avant, '\nOrthophoniste\n06 39 98 34 21');
    }
  });

  test('après un tiret, ou en fin de texte', () async {
    const avant = 'Voici le document demandé.\n\n';
    for (final tiret in ['— ', '– ', '- ']) {
      await masque('$avant$tiret', '');
    }
    await masque(avant, '');
    await masque(avant, '\n\n');
  });

  test('un premier mot hors du fichier des prénoms reste lisible', () async {
    for (final texte in [
      'Zorvaline Quorvaux\nAccueil\n06 39 98 34 21',
      'Voici le document.\n\n— Zorvaline Quorvaux',
      'Voici le document.\n\nZorvaline Quorvaux',
    ]) {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, contains('Zorvaline Quorvaux'));
    }
  });

  test('enseignes au-dessus d’un téléphone : lisibles', () async {
    for (final enseigne in [
      'Atelier Fleuri',
      'Côte Verte',
      'Alliance Domicile',
      'Compte Rendu',
      'Tableau Nutrition',
    ]) {
      final r = await Ecluse.redact('$enseigne\nAccueil\n06 39 98 34 21');
      expect(r.maskedText, startsWith(enseigne));
    }
  });

  test('au milieu du texte, sans preuve ni tiret, rien ne change', () async {
    for (final texte in [
      'Maelanh Quorvaux\nDevis du mois.',
      'Le matériel vient de chez\nMaelanh Quorvaux\n06 39 98 34 21',
    ]) {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, contains('Maelanh Quorvaux'), reason: texte);
    }
  });
}
