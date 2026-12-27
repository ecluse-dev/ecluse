import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1435 : « Prénom Nom » à prénom absent du fichier compilé (effectif < 20),
/// seul sur sa ligne au-dessus d'un téléphone. Données inventées.
void main() {
  bool couvert(Iterable<(int, int)> empans, int debut, int fin) {
    for (var i = debut; i < fin; i++) {
      if (!empans.any((e) => e.$1 <= i && i < e.$2)) return false;
    }
    return true;
  }

  test('le prénom et le nom inconnus sont masqués, à leur place', () async {
    for (final avant in ['', '--\n', 'Merci de votre retour.\n\n']) {
      final texte = '${avant}Zorvaline Quorvaux\nOrthophoniste\n'
          '06 39 98 34 21';
      final r = await Ecluse.redact(texte);
      final debut = avant.length;
      final empans = [for (final e in r.entities) (e.start, e.end)];
      expect(couvert(empans, debut, debut + 'Zorvaline'.length), isTrue);
      expect(couvert(empans, debut + 10, debut + 18), isTrue);
      expect(r.maskedText, contains('Orthophoniste'));
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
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

  test('sans téléphone, la ligne reste telle qu’avant', () async {
    for (final suite in ['Devis du mois.', '12 rue des Lilas, 25000 Dole']) {
      final r = await Ecluse.redact('Zorvaline Quorvaux\n$suite');
      expect(r.maskedText, startsWith('Zorvaline Quorvaux'));
    }
  });

  test('au milieu d’un paragraphe, la ligne reste telle qu’avant', () async {
    final r = await Ecluse.redact(
        'Le matériel vient de chez\nZorvaline Quorvaux\n06 39 98 34 21');
    expect(r.maskedText, contains('Zorvaline Quorvaux'));
  });
}
