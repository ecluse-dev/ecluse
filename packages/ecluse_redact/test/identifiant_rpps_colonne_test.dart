import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1380 : sous un en-tête « RPPS », un numéro à clé fausse reste masqué,
/// comme derrière son libellé en prose. Numéros inventés, clés calculées puis
/// faussées.
String _rpps(int graine, {bool juste = false}) {
  final tete = '1${(graine * 7919 + 100000007) % 1000000000}'.padRight(10, '3');
  var somme = 0;
  for (var i = 0; i < tete.length; i++) {
    var c = int.parse(tete[tete.length - 1 - i]) * (i.isEven ? 2 : 1);
    if (c > 9) c -= 9;
    somme += c;
  }
  final cle = (10 - somme % 10) % 10;
  return '$tete${juste ? cle : (cle + 1) % 10}';
}

void main() {
  for (final entete in ['RPPS', 'N° RPPS', 'n° rpps', 'Numéro RPPS']) {
    for (final sep in ['|', '\t', ';', ',']) {
      final a = _rpps(1);
      final b = _rpps(2);
      final valeurs = [a, '${b.substring(0, 1)} ${b.substring(1)}'];
      final texte = 'Matricule$sep$entete\nA12$sep${valeurs[0]}\n'
          'B34$sep${valeurs[1]}';
      test('masqué sous « $entete », séparateur ${sep.codeUnits}', () async {
        final r = await Ecluse.redact(texte);
        for (final v in valeurs) {
          expect(r.maskedText, isNot(contains(v)), reason: r.maskedText);
        }
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    }
  }

  test('200 colonnes de nombres sous un autre en-tête inchangées', () async {
    const entetes = ['Référence', 'N° de commande', 'Code article', 'Lot'];
    for (var i = 0; i < 200; i++) {
      final texte = 'Poste;${entetes[i % 4]}\nA12;${_rpps(i)}\n'
          'B34;${_rpps(i + 500)}';
      expect((await Ecluse.redact(texte)).maskedText, texte);
    }
  });
}
