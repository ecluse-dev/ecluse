import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1361 : nom à particule, ou « Prénom NOM », seul sur sa ligne au-dessus
/// de coordonnées ou d'une date de naissance.
void main() {
  Future<void> masque(
      String ligne, String preuve, List<String> attendus) async {
    final texte = '$ligne\n$preuve\n';
    final r = await Ecluse.redact(texte);
    for (final mot in attendus) {
      final debut = texte.indexOf(mot);
      for (var i = debut; i < debut + mot.length; i++) {
        expect(r.entities.any((e) => e.start <= i && i < e.end), isTrue,
            reason: '$ligne : position $i');
      }
    }
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
  }

  test('particules en capitales et en minuscules', () async {
    await masque('Arjun DE LA ROCHE-AUBERT', 'Tél : 06 12 34 56 78',
        ['Arjun', 'ROCHE-AUBERT']);
    await masque(
        'JOSIANE VAN DEN BERGHE', 'née le 12/04/1987', ['JOSIANE', 'BERGHE']);
    await masque('Josiane d’Aubigny', '12 rue des Lilas, 25000 Besançon',
        ['Josiane', 'Aubigny']);
  });

  test('« Prénom NOM » au-dessus d’une date de naissance', () async {
    await masque(
        'Nour KONÉ', 'Date de naissance : 24/06/1999', ['Nour', 'KONÉ']);
  });

  test('titres de CV au-dessus de coordonnées : lisibles', () async {
    for (final titre in [
      'OUVRIER DU BÂTIMENT',
      'CUISINIER DE COLLECTIVITÉ',
      'EXPÉRIENCE DE TERRAIN',
      'CHEF DE PROJET',
      "MAÎTRE D'HÔTEL",
      'Agent DE SERVICE',
    ]) {
      final r = await Ecluse.redact('$titre\n12 rue des Lilas, 25000 Besançon');
      expect(r.maskedText, startsWith(titre));
    }
  });

  test('sans preuve dessous, la ligne reste telle qu’avant', () async {
    final r =
        await Ecluse.redact('Gwenaël DE LA ROCHE-AUBERT\nDevis du mois.\n');
    expect(r.maskedText, contains('ROCHE-AUBERT'));
  });
}
