import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_redact/src/heuristics/identifiant_ocr_detector.dart';
import 'package:ecluse_redact/src/heuristics/telephone_date_ocr_detector.dart';
import 'package:test/test.dart';

/// P2-846 : masquages en trop introduits par la relecture des lettres d'OCR
/// (P2-826 et P2-837), relevés par la sonde sur #1327 (troisième passage) et
/// #1342.
///
/// 1. « Il » (mot) et « l' » (article) sont faits de lettres relues ; ils
///    prolongeaient un numéro étranger ou une date sans année alors que le
///    texte ne contient aucune erreur d'OCR (28 cas de la sonde).
/// 2. Une série d'au moins quatre nombres de trois chiffres (glycémies,
///    chambres, tableau) n'est pas un identifiant sans libellé ; « III » (chiffre
///    romain) non plus.
///
/// Toutes les valeurs viennent de la graine 42, aucune donnée réelle.
void main() {
  const telDate = TelephoneDateOcrDetector();
  const sansLibelle = IdentifiantOcrSansLibelleDetector();

  group('« Il » et « l\' » ne prolongent plus un numéro ni une date', () {
    // 18 cas de numéros étrangers (sonde #1327, 3e passage) + 10 dates.
    final cas = <String>[
      for (final n in ['+352 26 12 34', '+49 30 12345678', '+39 06 1234 567'])
        for (final f in [
          'Tél {n} Il rappellera demain',
          'Tél {n} l’après-midi',
          'Joindre sa fille au {n} l\'après-midi',
          'Contact : {n} l’épouse',
        ])
          f.replaceFirst('{n}', n),
      for (final n in ['+32 2 345 67 89', '+213 21 12 34 56'])
        for (final f in [
          'Tél {n} l’après-midi',
          'Joindre sa fille au {n} l\'après-midi',
          'Contact : {n} l’épouse',
        ])
          f.replaceFirst('{n}', n),
      'Né le 3 avril. Il pèse 3 kg',
      'Né le 3 avril Il pèse 3 kg',
      'Née le 12 mars\nIl y a eu une césarienne',
      'Mme Lambert, née le 12 mars. Il faut la rappeler',
      'Projet né le 5 mai. Il avance bien',
      'Projet né le 5 mai Il avance',
      'Le service est né le 12 mars. Il compte 20 lits',
      'Association née le 3 juin\nIl reste à voter les statuts',
      'Idée née le 14 juillet. Il faut la noter',
      'Partenariat né le 2 octobre. Il court encore',
    ];

    test('28 cas', () {
      expect(cas, hasLength(28));
    });

    for (final texte in cas) {
      test(texte.replaceAll('\n', '⏎'), () async {
        // Aucune lettre d'OCR n'est à lire : le détecteur ne dit rien.
        expect(telDate.detect(texte), isEmpty);
        // Le mot qui suit reste dans le texte envoyé.
        final suite = texte.contains('Il ')
            ? texte.substring(texte.indexOf('Il '))
            : texte.substring(texte.indexOf(RegExp('l[\'’]')));
        final r = await Ecluse.redact(texte);
        expect(r.maskedText, contains(suite));
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    }

    test('« Il » dernier groupe d\'un numéro français : toujours lu', () {
      // 06 39 98 12 11 écrit « Il » devant un mot en minuscules : rien ne
      // permet de dire que ce n'est pas le pronom, sauf que le numéro n'est
      // complet qu'avec lui.
      for (final texte in [
        'Joindre la famille au O6 39 98 12 Il pour le suivi.',
        'Tél O6 39 98 l2 Il demain',
        'Tél O6 39 Il 12 O5 demain',
      ]) {
        expect(telDate.detect(texte), isNotEmpty, reason: texte);
      }
    });

    test('un vrai numéro lu avec des lettres reste masqué', () async {
      for (final texte in [
        'Tél O6 39 98 l2 O5',
        'Tél O6 39 98 ll ll',
        'Joindre sa fille au O6 39 98 lO O1 demain',
        'Né le l2/O3/195O',
      ]) {
        expect(telDate.detect(texte), isNotEmpty, reason: texte);
      }
    });
  });

  /// Chiffre de contrôle (Luhn) pour que `corps + clé` soit valide.
  String abimeNombre(Random rng) {
    while (true) {
      final s = '${100 + rng.nextInt(900)}';
      if (!s.contains(RegExp('[01]'))) continue;
      return s
          .replaceAll('0', rng.nextBool() ? 'O' : 'o')
          .replaceAll('1', rng.nextBool() ? 'l' : 'I');
    }
  }

  String nombre3(Random rng) => '${100 + rng.nextInt(900)}';

  group('séries et chiffres romains : aucun identifiant sans libellé', () {
    test('« Annexe III » + deux nombres (1 000 tirages)', () {
      final rng = Random(42);
      var masques = 0;
      for (var i = 0; i < 1000; i++) {
        final texte = 'Annexe III ${nombre3(rng)} ${nombre3(rng)} pages.';
        if (sansLibelle.detect(texte).isNotEmpty) masques++;
      }
      // Mesure d'origine (sonde #1342) : 106 sur 1 000.
      expect(masques, lessThan(100));
      expect(masques, 0);
    });

    for (final n in [4, 6, 7]) {
      for (final toutes in [false, true]) {
        test(
            'série de $n nombres de trois chiffres, '
            '${toutes ? 'toutes' : 'une'} abîmée(s) (1 000 tirages)', () {
          final rng = Random(42);
          var masques = 0;
          for (var i = 0; i < 1000; i++) {
            final valeurs = [for (var k = 0; k < n; k++) nombre3(rng)];
            if (toutes) {
              for (var k = 0; k < n; k++) {
                valeurs[k] = abimeNombre(rng);
              }
            } else {
              valeurs[rng.nextInt(n)] = abimeNombre(rng);
            }
            final texte = 'Relevé : ${valeurs.join(' ')} mg/dl.';
            if (sansLibelle.detect(texte).isNotEmpty) masques++;
          }
          expect(masques, 0);
        });
      }
    }

    test('série à tabulations', () {
      final rng = Random(42);
      var masques = 0;
      for (var i = 0; i < 1000; i++) {
        final valeurs = [for (var k = 0; k < 4; k++) nombre3(rng)];
        valeurs[rng.nextInt(4)] = abimeNombre(rng);
        if (sansLibelle.detect('Relevé\t${valeurs.join('\t')}').isNotEmpty) {
          masques++;
        }
      }
      expect(masques, 0);
    });

    test('trois nombres seuls : toujours lus (écriture 3-3-3)', () {
      // 068 246 289 est de Luhn juste ; le premier groupe est lu « O68 ».
      final r = sansLibelle.detect('Relevé : O68 246 289 puis fin.');
      expect(r, hasLength(1));
      expect(r.single.type, EntityType.finess);
      // Un quatrième nombre de trois chiffres en fait une série : rien.
      expect(sansLibelle.detect('Relevé : O68 246 289 123 puis fin.'), isEmpty);
    });

    test('un numéro de neuf chiffres collé reste lu près d\'une série', () {
      expect(sansLibelle.detect('Relevé : O68246289 puis 120 130 140 150.'),
          isNotEmpty);
    });

    test('« III » après un mot de chiffre romain : pas un numéro', () {
      // 111 246 005 est de Luhn juste.
      expect(sansLibelle.detect('Réf. III 246 005 à vérifier.'), hasLength(1));
      for (final mot in ['Annexe', 'tome', 'Stade', 'Chapitre']) {
        expect(sansLibelle.detect('$mot III 246 005 pages.'), isEmpty,
            reason: mot);
      }
      // Pas le mot entier : « Notre-Annexe » mais aussi « Annexes »
      expect(sansLibelle.detect('Annexes III 246 005 pages.'), hasLength(1));
    });

    test('« l’ » collé derrière un numéro n\'est pas sa clé', () {
      // 5-5-1 : la clé « l » suivie d'une apostrophe est l'article.
      final r = sansLibelle.detect('Sur 95 429 176 l’assurance paie.');
      expect(r, isEmpty);
    });
  });

  test('le détecteur à libellé n\'est pas touché', () {
    const d = IdentifiantOcrDetector();
    expect(d.detect('FINESS : O68246289'), isNotEmpty);
  });
}
