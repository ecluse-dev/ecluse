import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1174 : « numéro / n° » suivi d'un libellé d'une personne soignée (liste
/// de la fiche 1 de P2-1148). Valeurs fabriquées, graine fixe.
void main() {
  final alea = Random(1174);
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
    'de séjour': 'sejour',
    'de venue': 'venue',
    'd’admission': 'admission',
    'd’hospitalisation': 'hospitalisation',
    'de passage aux urgences': 'passage_aux_urgences',
    'de prélèvement': 'prelevement',
    'd’échantillon': 'echantillon',
    'd’examen': 'examen',
    'd’accession': 'accession',
    'd’anatomopathologie': 'anatomopathologie',
    'd’ordonnance': 'ordonnance',
    'de prescription': 'prescription',
    'de bracelet d’identification': 'bracelet_identification',
    'de bracelet': 'bracelet',
    'd’inclusion': 'inclusion',
    'd’anonymat': 'anonymat',
    'de donneur': 'donneur',
    'de receveur': 'receveur',
    'd’ALD': 'ald',
    'de prise en charge': 'prise_en_charge',
    'de bon de transport': 'bon_de_transport',
    'de feuille de soins': 'feuille_de_soins',
  };

  // « Numéro de … » en ligne, « Libellé : », tableau, JSON à clé dérivée.
  final formes = <String, String Function(String, String, String)>{
    'ligne': (l, c, v) => 'Transmission.\nNuméro $l $v à classer.\nFin.',
    'deux-points': (l, c, v) => 'Numéro $l : $v',
    'n°': (l, c, v) => 'Vu ce jour, n° $l $v.',
    'tableau': (l, c, v) => 'Service;Numéro $l\nCardiologie;$v\n',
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

  const choses = [
    'de facture', 'de devis', 'de commande', 'de reçu', 'de lit', //
    'de service', 'de lot de vaccin', 'de télétransmission', 'de formation',
    'de ticket',
  ];

  test('200 témoins « chose » : la valeur reste lisible', () async {
    var masques = 0;
    var total = 0;
    for (final l in choses) {
      for (var i = 0; i < 20; i++) {
        // Neuf chiffres à clé de Luhn (FINESS) exclus : hors de ce libellé.
        final v = valeur(const [0, 1, 3, 5, 6, 8][i % 6]);
        final f = formes.values.elementAt(i % 6);
        final t = f(l, l.substring(3).replaceAll(' ', '_'), v);
        final r = await Ecluse.redact(t);
        total++;
        if (!r.maskedText.contains(v)) masques++;
      }
    }
    expect(total, 200);
    expect(masques, 0);
  });

  test('sans « numéro », le mot seul n’annonce rien', () async {
    for (final t in const [
      'Le séjour 24000 est clos depuis l’examen 12 de mai.',
      'La prise en charge 24000 euros est validée.',
      'Numéro de séjour : à renseigner',
      'Numéro d’examen 12',
      'Ordonnance du 12/03/2026',
      'Numéro d’ordonnance du 12/03/2026',
      'Numéro de séjour de 2025 à 2026',
      'Numéro d’examen au 12/03/2026 à 14h30',
    ]) {
      final r = await Ecluse.redact(t);
      expect(r.maskedText, t, reason: t);
    }
  });
}
