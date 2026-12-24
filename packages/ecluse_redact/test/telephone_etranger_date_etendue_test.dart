import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1005, troisième reprise : avec l'option « dates et heures », les dates et
/// les heures passent d'abord, et un téléphone étranger qui les chevauche est
/// rogné à leur bord. Numéros inventés, graine fixe.
void main() {
  const options = {FamilleEtendue.dates, FamilleEtendue.heures};

  const suites = [
    ' 12 mars 2026', ', 12 mars 2026', ' - 12 mars 2026', //
    ',\t12 mars 2026', ', 3 et 4 mars', ' et 30 mai', ' à 15 mai',
    ' 12-14 mars', ' 2026-03-12', ' 14h30', ' 12:30', ' 20 h', ' 12 h',
    ' 1er avril', ' 3 au 7 février', ' 9 h 15', ' 12\u00A0mars',
    ' 03 mars 2026', ' 20 mai dernier', ' 19 juin',
  ];

  String chiffres(Random r, int n) =>
      List.generate(n, (_) => 1 + r.nextInt(9)).join();
  final gabarits = <String Function(Random)>[
    (r) => '+45 ${List.generate(4, (_) => chiffres(r, 2)).join(' ')}',
    (r) => '+45 41 64 52 ${10 + r.nextInt(22)}',
    (r) => '(+45) 41 64 52 ${10 + r.nextInt(22)}',
    (r) => '+358 12 35 64 ${10 + r.nextInt(22)}',
    (r) => '+298 ${chiffres(r, 2)} ${chiffres(r, 2)} ${10 + r.nextInt(22)}',
    (r) => '+682 21 345',
    (r) => '+690 1234',
  ];

  Future<List<bool>> masques(String texte, Set<FamilleEtendue> etendu) async {
    final entites = await Ecluse.detect(texte, etendu: etendu);
    final vu = List.filled(texte.length, false);
    for (final e in entites) {
      vu.fillRange(e.start, e.end, true);
    }
    return vu;
  }

  test('aucun caractère de date ou d\'heure ne repart en clair', () async {
    final alea = Random(1005);
    final perdus = <String>[];
    // Référence : la détection sans le téléphone, qui ne peut donc ni mordre
    // sur une date ni la faire écarter.
    final sansTelephone = [
      for (final d in Ecluse.defaultDetectors)
        if (d.name != 'telephone') d,
    ];
    for (var i = 0; i < 40; i++) {
      for (final gabarit in gabarits) {
        final numero = gabarit(alea);
        // Numéro lu quand rien ne le suit : ses chiffres restent masqués.
        final seul = await masques('Tél $numero merci', options);
        final chiffres = [
          for (var k = 4; k < 4 + numero.length; k++)
            if (RegExp('[0-9]').hasMatch('Tél $numero'[k])) k,
        ];
        final lu = chiffres.every((k) => seul[k]);
        for (final suite in suites) {
          final texte = 'Tél $numero$suite merci';
          final vu = await masques(texte, options);
          final attendu = await Ecluse.detect(
            texte,
            detectors: sansTelephone,
            etendu: options,
          );
          // Lettres et chiffres : l'espace entre deux masques peut rester.
          final perdu = attendu.any(
            (e) => [for (var k = e.start; k < e.end; k++) k]
                .any((k) => !vu[k] && RegExp(r'[0-9a-zé]').hasMatch(texte[k])),
          );
          if (perdu || (lu && chiffres.any((k) => !vu[k]))) perdus.add(texte);
          final r = await Ecluse.redact(texte, etendu: options);
          expect(Ecluse.restore(r.maskedText, r.mapping), texte);
        }
      }
    }
    expect(perdus, isEmpty);
  });

  test('le numéro garde son « + », la date reste entière', () async {
    final r = await Ecluse.redact(
      'Tél +45 41 64 52 29, 12 mars 2026',
      etendu: options,
    );
    expect(r.maskedText, 'Tél [TELEPHONE_1] [DATE_1]');
  });

  test('un numéro français n\'est pas rogné', () async {
    for (final texte in [
      'Tél 06 39 98 41 27 mars 2026',
      'Tél +33 6 39 98 41 27 mars 2026',
    ]) {
      final r = await Ecluse.redact(texte, etendu: options);
      expect(r.maskedText, startsWith('Tél [TELEPHONE_1] mars'), reason: texte);
    }
  });

  test('chaque option seule rogne sur ce qu\'elle masque', () async {
    final dates = await Ecluse.redact(
      'Tél +45 41 64 52 29, 12 mars 2026',
      etendu: const {FamilleEtendue.dates},
    );
    expect(dates.maskedText, 'Tél [TELEPHONE_1] [DATE_1]');
    final heures = await Ecluse.redact(
      'Tél +299 32 12 12 14h30',
      etendu: const {FamilleEtendue.heures},
    );
    expect(heures.maskedText, 'Tél [TELEPHONE_1] [HEURE_1]');
  });
}
