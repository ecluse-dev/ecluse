import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Noms inventés : « é » et « e » aux mêmes places.
List<(String, String)> paires(int n) {
  const debuts = ['Kér', 'Tél', 'Vér', 'Bré', 'Mév', 'Quél', 'Drév', 'Zéb'];
  const milieux = ['va', 'mi', 'lou', 'ba', 'ti', 'go', 'ran', 'po'];
  const fins = ['dic', 'mont', 'rix', 'nau', 'vart', 'zan', 'quin', 'lac'];
  final alea = Random(1547);
  final s = <String>{};
  while (s.length < n) {
    s.add('${debuts[alea.nextInt(8)]}${milieux[alea.nextInt(8)]}'
        '${fins[alea.nextInt(8)]}');
  }
  return [for (final a in s) (a, a.replaceAll('é', 'e'))];
}

void main() {
  test('accent perdu ou ajouté : la reprise tient, dans les trois casses',
      () async {
    var clairs = 0;
    var essais = 0;
    for (final (avec, sans) in paires(50)) {
      for (final (appris, repris) in [(avec, sans), (sans, avec)]) {
        for (final casse in [
          (String m) => m,
          (String m) => m.toLowerCase(),
          (String m) => m.toUpperCase(),
        ]) {
          for (final amorce in ['M.', 'Julie']) {
            final d = Dossier();
            await Ecluse.redact('$amorce ${casse(appris)} est passé.',
                dossier: d);
            final t = 'Vu ${casse(repris)} ce matin.';
            final r = await Ecluse.redact(t, dossier: d);
            essais++;
            if (r.maskedText.contains(casse(repris))) clairs++;
            expect(Ecluse.restore(r.maskedText, r.mapping), t);
          }
        }
      }
    }
    expect(clairs, 0, reason: 'sur $essais');
  });

  test('aucun mot ordinaire n\'est repris', () async {
    for (final (nom, mot) in [
      ('Pécheur', 'pêcheur'),
      ('Pêcheur', 'pécheur'),
      ('Côte', 'cote'),
      ('Passé', 'passe'),
    ]) {
      final d = Dossier();
      await Ecluse.redact('M. $nom est passé.', dossier: d);
      for (final t in [
        'Le $mot est prêt.',
        '${mot[0].toUpperCase()}${mot.substring(1)} à revoir.',
      ]) {
        final r = await Ecluse.redact(t, dossier: d);
        expect(r.maskedText, t, reason: '$nom puis $mot');
      }
    }
  });
}
