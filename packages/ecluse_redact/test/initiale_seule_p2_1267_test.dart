import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1267 : « L. Patronyme » seul sur sa ligne.
void main() {
  Future<String> envoye(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  test('200 signatures « L. Patronyme » : aucune en clair', () async {
    const debuts = ['Quor', 'Drou', 'Vau', 'Stel', 'Fau', 'Ner', 'Pel', 'Kerv'];
    const fins = ['vaux', 'vier', 'relec', 'mont', 'adec'];
    final enClair = <int>[];
    for (var i = 0; i < 200; i++) {
      final nom = '${debuts[i % debuts.length]}${fins[(i ~/ 8) % fins.length]}';
      final initiale = 'ABCDEFGHJK'[i % 10];
      final ligne = '$initiale. ${i.isEven ? nom : nom.toUpperCase()}';
      final texte = [
        ligne,
        'Confrère,\n\n$ligne',
        'De : $ligne',
        'Le 12/03/2026\n$ligne\nAvocat au barreau',
      ][(i ~/ 2) % 4];
      final sortie = (await envoye(texte)).toLowerCase();
      if (sortie.contains(nom.toLowerCase())) enClair.add(i);
    }
    expect(enClair, isEmpty);
  });

  test('un intertitre lettré reste lisible', () async {
    for (final texte in const [
      'V. Discussion',
      'A. Annexe',
      'B. Procédure',
      'G. Moyens',
      'P. Ci-joint',
      'B. Besançon',
      'De : S. Comptabilité',
    ]) {
      expect(await envoye(texte), texte);
    }
  });
}
