import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-818 (étape T4 de `agent/specs/P2-809.md`) : un tableur perd le zéro de
/// tête d'un numéro saisi comme un nombre (`0612345678` → `612345678`). Sous un
/// en-tête « Téléphone » ou « FINESS », le nombre redevenu valide avec son zéro
/// est masqué. Tableaux fabriqués ici (graine 42), noms et numéros inventés ;
/// chemin mesuré : `Ecluse.redact` (ce que reçoit le LLM).

const _prenoms = ['Camille', 'Julien', 'Nadia', 'Hugo', 'Inès', 'Mathis'];
const _noms = ['Vasseur', 'Durand', 'Perrot', 'Benali', 'Aubry', 'Kaya'];

/// FINESS inventé de neuf chiffres, clé de Luhn juste, qui commence par 0.
String _finessEnZero(Random r) {
  while (true) {
    final sept = List.generate(7, (_) => r.nextInt(10)).join();
    for (var cle = 0; cle < 10; cle++) {
      final complet = '0$sept$cle';
      if (isLuhnValid(complet)) return complet;
    }
  }
}

/// Téléphone inventé `0X XX XX XX XX` (X de 1 à 9 en deuxième position).
String _telephoneEnZero(Random r) =>
    '0${1 + r.nextInt(9)}${List.generate(8, (_) => r.nextInt(10)).join()}';

String _sansZero(String s) => s.replaceFirst(RegExp(r'^0'), '');

void main() {
  group('zéro de tête perdu sous un en-tête (tableaux de 5 personnes)', () {
    for (final sep in ['\t', ';', ',']) {
      test('séparateur ${sep == '\t' ? 'tabulation' : sep} : 0 / 500 en clair',
          () async {
        final r = Random(42);
        var telephonesEnClair = 0;
        var finessEnClair = 0;
        for (var t = 0; t < 100; t++) {
          final lignes = [
            'Nom${sep}Prénom${sep}Téléphone${sep}FINESS${sep}Poids'
          ];
          final brutes = <(String, String)>[];
          for (var i = 0; i < 5; i++) {
            final tel = _sansZero(_telephoneEnZero(r));
            final fin = _sansZero(_finessEnZero(r));
            brutes.add((tel, fin));
            lignes.add('${_noms[r.nextInt(6)]}$sep${_prenoms[r.nextInt(6)]}'
                '$sep$tel$sep$fin${sep}${50 + r.nextInt(50)}');
          }
          final texte = lignes.join('\n');
          final res = await Ecluse.redact(texte);
          for (final (tel, fin) in brutes) {
            if (res.maskedText.contains(tel)) telephonesEnClair++;
            if (res.maskedText.contains(fin)) finessEnClair++;
          }
          expect(Ecluse.restore(res.maskedText, res.mapping), texte);
        }
        expect(telephonesEnClair, 0, reason: 'téléphones en clair sur 500');
        expect(finessEnClair, 0, reason: 'FINESS en clair sur 500');
      });
    }
  });

  group('tableau sans colonne de noms, lignes qui finissent par un chiffre',
      () {
    // La vue de détection soude deux lignes qui finissent et commencent par un
    // chiffre : la règle lit le texte d'origine.
    for (final (texte, secrets) in <(String, List<String>)>[
      (
        'Téléphone,Lits\n612345679,40\n712345678,12\n',
        ['612345679', '712345678'],
      ),
      (
        'Téléphone;FINESS;Lits\r\n612345679;;40\r\n 712345678 ;;12\r\n',
        ['612345679', '712345678'],
      ),
      (
        'Tél.\tPoids\n698765432\t72\n612345679\t68',
        ['698765432', '612345679'],
      ),
    ]) {
      test(texte.replaceAll(RegExp(r'[\r\n]+'), ' / '), () async {
        final r = await Ecluse.redact(texte);
        for (final secret in secrets) {
          expect(r.maskedText, isNot(contains(secret)), reason: texte);
        }
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    }
  });

  group('témoins : rien ne change hors du contexte', () {
    for (final (texte, motif) in <(String, String)>[
      // Neuf chiffres sous d'autres en-têtes : un nombre ordinaire.
      (
        'Référence\tPoids\tQuantité\n612345679\t72\t4\n498765432\t68\t2',
        'en-tête sans lien'
      ),
      // Un téléphone déjà complet n'est pas touché par cette règle (masqué par
      // le détecteur de téléphone).
      ('Code\tPoids\n612345679\t72', 'sans en-tête de téléphone'),
      // Texte courant : « Téléphone : » n'est pas un tableau.
      (
        'Téléphone : à rappeler demain ; budget de 612345679 euros.',
        'phrase, pas un tableau'
      ),
    ]) {
      test(motif, () async {
        final r = await Ecluse.redact(texte);
        expect(r.maskedText, texte, reason: motif);
      });
    }

    test('sous « Téléphone » : huit chiffres, dix chiffres, lettres', () async {
      const texte = 'Téléphone\tPoids\n61234567\t72\n6123456789\t70\nabc\t68';
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, contains('61234567'));
      expect(r.maskedText, contains('abc'));
    });

    test('sous « FINESS » : huit chiffres de clé fausse avec le zéro',
        () async {
      // 0 + 12345678 : clé de Luhn fausse, donc pas un FINESS.
      expect(isLuhnValid('012345678'), isFalse);
      const texte = 'FINESS\tLits\n12345678\t40';
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, texte);
    });

    test('tableau incohérent : pas de refus nouveau', () async {
      const texte = 'Téléphone\tPoids\n612345678\t72\n498765432\n1\t2\t3';
      final r = await Ecluse.redact(texte);
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  });

  group('types et positions', () {
    test('téléphone puis FINESS, cellules entières', () {
      const texte = 'Téléphone\tFINESS\n612345678\t';
      final e = const ZeroDeTeteDetector().detect(texte);
      expect(e.single.type, EntityType.telephone);
      expect(texte.substring(e.single.start, e.single.end), '612345678');
    });

    test('FINESS de clé juste avec son zéro', () {
      final fin = _finessEnZero(Random(7));
      final texte = 'FINESS\tLits\n${_sansZero(fin)}\t40';
      final e = const ZeroDeTeteDetector().detect(texte);
      expect(e.single.type, EntityType.finess);
      expect(texte.substring(e.single.start, e.single.end), _sansZero(fin));
    });
  });
}
