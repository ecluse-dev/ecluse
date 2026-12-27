import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1542 : FINESS, ADELI, SIREN, SIRET écrits avec des points, des tirets ou
/// des barres partaient en clair derrière leur sigle. Numéros inventés, clé de
/// Luhn calculée.
String _luhn(String tete) {
  var somme = 0;
  for (var i = 0; i < tete.length; i++) {
    var c = int.parse(tete[tete.length - 1 - i]) * (i.isEven ? 2 : 1);
    if (c > 9) c -= 9;
    somme += c;
  }
  return '$tete${(10 - somme % 10) % 10}';
}

void main() {
  final numeros = {
    'FINESS': (_luhn('39000123'), [2, 3, 3, 1]),
    'ADELI': (_luhn('25100456'), [2, 1, 5, 1]),
    'SIREN': (_luhn('73829411'), [3, 3, 3]),
    'SIRET': (_luhn('7382941100012'), [3, 3, 3, 5]),
  };
  for (final e in numeros.entries) {
    final (n, tailles) = e.value;
    var i = 0;
    final groupes = [for (final t in tailles) n.substring(i, i += t)];
    for (final sep in ['.', '-', '/', ' - ']) {
      final x = groupes.join(sep);
      for (final texte in [
        '${e.key} : $x',
        'N° ${e.key}\n$x',
        '${e.key}$x',
        'Nom;${e.key}\nZorbavel;$x\n',
        'Nom\tN° ${e.key}\nZorbavel\t($x)\n',
      ]) {
        test('masqué : ${texte.replaceAll('\n', '⏎')}', () async {
          final r = await Ecluse.redact(texte);
          expect(r.maskedText, isNot(contains(groupes.last + ')')));
          expect(r.maskedText, isNot(contains(x)), reason: r.maskedText);
        });
      }
    }
  }

  test('inchangés : dates, versions, clé fausse, sans sigle', () async {
    final faux = numeros['FINESS']!.$1;
    final cle = (int.parse(faux[8]) + 1) % 10;
    for (final texte in [
      'FINESS : 12/05/2024',
      'SIRET : 12-05-2024',
      'Version SIREN : v2.14.3',
      'FINESS : 39.000.123.$cle',
      'Référence 390-001-230 reçue',
      'Nom;FINESS\nZorbavel;12.05.2024\n',
    ]) {
      final r = await Ecluse.redact(texte);
      expect(
        r.entities.map((x) => x.type.name),
        isNot(anyOf(contains('finess'), contains('siren'), contains('adeli'))),
        reason: texte,
      );
    }
  });
}
