import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1089 : la vue de détection retire un « _ » final comme une marque
/// Markdown ; la clé n'a alors plus sa longueur et partait en clair. Clés
/// générées, aucune n'est réelle.
void main() {
  const alphabet =
      'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';
  // Préfixe -> longueur du corps (formats à longueur fixe ou bornée).
  const formats = {
    'AIza': 35,
    'sq0atp-': 22,
    'sq0csp-': 43,
    'EAAA': 60,
    'GOCSPX-': 28,
    'ya29.': 40,
  };

  List<String> cles(String prefixe, String fin) {
    final alea = Random(1089);
    final n = formats[prefixe]! - fin.length;
    return [
      for (var i = 0; i < 500; i++)
        '$prefixe'
            '${List.generate(n, (_) => alphabet[alea.nextInt(alphabet.length)]).join()}'
            '$fin',
    ];
  }

  for (final prefixe in formats.keys) {
    for (final fin in ['_', '-', '_-']) {
      test('$prefixe… finissant par « $fin » : masquée en entier', () async {
        var enClair = 0;
        for (final cle in cles(prefixe, fin)) {
          final r = await Ecluse.redact('Voici la clé $cle.');
          if (r.maskedText != 'Voici la clé [SECRET_1].') enClair++;
        }
        expect(enClair, 0);
      });
    }

    test('$prefixe… : dossier, et restauration refusée', () async {
      final dossier = Dossier();
      for (final cle in cles(prefixe, '_').take(100)) {
        final r = await Ecluse.redact('Clé : $cle', dossier: dossier);
        expect(r.maskedText.contains(cle.substring(prefixe.length)), isFalse);
        expect(dossier.restore(r.maskedText).contains(cle), isFalse);
      }
      dossier.fermer();
    });
  }

  test('en italique ou en gras, la clé reste masquée', () async {
    final cle = cles('AIza', '_').first;
    final sans = cles('AIza', '').first;
    for (final t in ['**$cle**', '`$cle`', '_${sans}_', '__${sans}__']) {
      final r = await Ecluse.redact('La clé $t est à changer.');
      expect(r.maskedText.contains(sans.substring(4, 20)), isFalse,
          reason: 'forme ${t.substring(0, 2)}');
      expect(r.maskedText.contains(cle.substring(4, 20)), isFalse);
    }
    final phrase = await Ecluse.redact('_La clé est ${sans}_');
    expect(phrase.maskedText.contains(sans), isFalse);
  });

  test('une clé à soulignement final à côté d\'une clé en gras', () async {
    final a = cles('AIza', '_')[0];
    final b = cles('GOCSPX-', '')[1];
    final r = await Ecluse.redact('Clés : $a puis **$b**, merci.');
    expect(r.maskedText, 'Clés : [SECRET_1] puis **[SECRET_2]**, merci.');
  });
}
