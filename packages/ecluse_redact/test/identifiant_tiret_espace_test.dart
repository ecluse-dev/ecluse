import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1540 : « espace, tiret, espace » entre les groupes d'un NIR, d'un RPPS ou
/// d'un IBAN laissait tout le numéro en clair, même à clé juste. Numéros
/// inventés, clés calculées.
void main() {
  String nir() {
    const tete = '1850539123456';
    return '$tete${(97 - int.parse(tete) % 97).toString().padLeft(2, '0')}';
  }

  String rpps() {
    const tete = '1000123456';
    var somme = 0;
    for (var i = 0; i < tete.length; i++) {
      var c = int.parse(tete[tete.length - 1 - i]) * (i.isEven ? 2 : 1);
      if (c > 9) c -= 9;
      somme += c;
    }
    return '$tete${(10 - somme % 10) % 10}';
  }

  String iban() {
    const bban = '30006000011234567890189';
    var m = 0;
    for (final c in '${bban}152700'.split('')) {
      m = (m * 10 + int.parse(c)) % 97;
    }
    return 'FR${(98 - m).toString().padLeft(2, '0')}$bban';
  }

  String coupe(String n, List<int> tailles, String sep) {
    var i = 0;
    return [
      for (final t in tailles)
        if (i < n.length) n.substring(i, (i += t) > n.length ? n.length : i),
    ].join(sep);
  }

  final cas = {
    'NIR': (nir(), [1, 2, 2, 2, 3, 3, 2]),
    'RPPS': (rpps(), [2, 3, 3, 3]),
    'IBAN': (iban(), [4, 4, 4, 4, 4, 4, 3]),
  };
  for (final e in cas.entries) {
    for (final sep in [' - ', ' -', '  -  ', ' – ']) {
      final x = coupe(e.value.$1, e.value.$2, sep);
      for (final texte in [
        '${e.key} : $x',
        '${e.key}\n$x',
        'Nom;${e.key}\nZorbavel;$x\n',
        if (e.key != 'RPPS') 'Merci de noter $x pour le dossier.',
      ]) {
        test('masqué : ${texte.replaceAll('\n', '⏎')}', () async {
          final r = await Ecluse.redact(texte);
          expect(r.maskedText, isNot(contains(x)), reason: r.maskedText);
          expect(r.maskedText, isNot(matches(RegExp(r'\d{3}'))),
              reason: r.maskedText);
        });
      }
    }
  }

  test('inchangés : plages de dates, d’heures et de nombres', () async {
    for (final texte in [
      'Horaires : 08h00 - 12h00 - 14h00 - 18h00',
      'Du 03/05/2026 - 12/11/2026 - 190 jours',
      'Lots 10001 - 100050',
      'Années 6093 - 4566 - 161',
      'Chambres 345 - 399 - 151 - 64 libres',
      'Effectifs : 82 - 301 - 59 - 3495',
      'Montants 66657 - 117 - 363 €',
    ]) {
      expect((await Ecluse.redact(texte)).maskedText, texte);
    }
  });
}
