import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1267 : les parties d'une affaire, « X c/ Y » et « Affaire : X / Y ».
void main() {
  Future<String> envoye(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  test('200 lignes de parties : aucun nom en clair', () async {
    const debuts = ['Quor', 'Drou', 'Vau', 'Stel', 'Fau', 'Ner', 'Pel', 'Kerv'];
    const fins = ['vaux', 'vier', 'relec', 'mont', 'adec'];
    String nom(int i) => '${debuts[i % debuts.length]}${fins[i % fins.length]}';
    final enClair = <int>[];
    for (var i = 0; i < 200; i++) {
      final a = nom(i);
      final b = nom(i + 3);
      final texte = [
        '$a c/ $b',
        'Affaire : $a c/ $b',
        'Affaire : $a / $b',
        'Dossier : Julie $a / $b',
        'Jugement $a C/ ${b.toUpperCase()} du 12/03/2026',
      ][(i ~/ 40) % 5];
      final sortie = (await envoye(texte)).toLowerCase();
      if (sortie.contains(a.toLowerCase()) ||
          sortie.contains(b.toLowerCase())) {
        enClair.add(i);
      }
    }
    expect(enClair, isEmpty);
  });

  test('ce qui n’oppose pas des personnes reste lisible', () async {
    for (final texte in const [
      'Besançon c/ Dijon',
      'Affaire : Besançon / Dijon',
      'Nord / Sud',
      'Dossier : Santé / Travail',
      'Dossier : Lundi / Jeudi',
      'Affaire : État c/ Département',
      'Envoi c/o Accueil',
    ]) {
      expect(await envoye(texte), texte);
    }
  });
}
