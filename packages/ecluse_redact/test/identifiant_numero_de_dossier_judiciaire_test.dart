import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1176 : « numéro / n° » suivi d'un libellé d'un dossier judiciaire, social
/// ou fiscal (liste de la fiche 3 de P2-1148). Les 200 témoins « chose » sont
/// ceux de `identifiant_numero_de_soin_test.dart`.
void main() {
  final alea = Random(1176);
  String chiffres(int n) =>
      List.generate(n, (i) => i == 0 ? 1 + alea.nextInt(9) : alea.nextInt(10))
          .join();
  String lettres(int n) =>
      List.generate(n, (_) => 'ABEFGHKLMQRSTUVZ'[alea.nextInt(16)]).join();

  // Les dix formes de valeur de la mesure P2-1148 : 5 à 10 chiffres, préfixes
  // de lettres, « 2026/… », trois groupes de trois.
  String valeur(int i) => switch (i % 10) {
        0 => chiffres(5),
        1 => chiffres(6),
        2 => chiffres(7),
        3 => chiffres(8),
        4 => chiffres(10),
        5 => '${lettres(1)}${chiffres(6)}',
        6 => '${lettres(2)}-${chiffres(6)}',
        7 => '${lettres(3)}${chiffres(5)}',
        8 => '2026/${chiffres(5)}',
        _ => '${chiffres(3)} ${chiffres(3)} ${chiffres(3)}',
      };

  const libelles = <String, String>{
    'd’affaire': 'affaire',
    'de répertoire général': 'repertoire_general',
    'de parquet': 'parquet',
    'd’écrou': 'ecrou',
    'd’aide juridictionnelle': 'aide_juridictionnelle',
    'de tutelle': 'tutelle',
    'de curatelle': 'curatelle',
    'fiscal': 'fiscal',
    'd’avis d’imposition': 'avis_imposition',
    'd’emprunteur': 'emprunteur',
    'de prêt': 'pret',
    'de sinistre': 'sinistre',
    'de bail': 'bail',
  };

  // « Numéro de … » en ligne, « Libellé : », tableau, JSON à clé dérivée.
  final formes = <String, String Function(String, String, String)>{
    'ligne': (l, c, v) => 'Transmission.\nNuméro $l $v à classer.\nFin.',
    'deux-points': (l, c, v) => 'Numéro $l : $v',
    'n°': (l, c, v) => 'Vu ce jour, n° $l $v.',
    'tableau': (l, c, v) => 'Service;Numéro $l\nGreffe;$v\n',
    'json': (l, c, v) => '{"numero_$c": "$v", "actif": true}',
    'camel': (l, c, v) =>
        '{"numero${c.split('_').map((m) => m[0].toUpperCase() + m.substring(1)).join()}": "$v"}',
  };

  for (final f in formes.entries) {
    test('forme ${f.key} : 0 valeur en clair, restauration exacte', () async {
      final clairs = <String, int>{};
      for (final l in libelles.entries) {
        for (var i = 0; i < 20; i++) {
          final v = valeur(i);
          final t = f.value(l.key, l.value, v);
          final r = await Ecluse.redact(t);
          expect(Ecluse.restore(r.maskedText, r.mapping), t);
          // En tout ou partie : aucun groupe de la valeur ne reste.
          if (v.split(' ').any(r.maskedText.contains)) {
            clairs[l.key] = (clairs[l.key] ?? 0) + 1;
          }
        }
      }
      expect(clairs, isEmpty);
    });
  }

  test('témoins : les numéros de chose restent lisibles', () async {
    for (final chose in [
      'de facture',
      'de devis',
      'de commande',
      'de lit',
      'de lot de vaccin',
      'd’affichage'
    ]) {
      final t = 'Numéro $chose : 4815162';
      expect((await Ecluse.redact(t)).maskedText, t);
    }
  });
}
