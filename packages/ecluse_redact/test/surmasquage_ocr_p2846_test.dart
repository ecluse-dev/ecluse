import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_redact/src/heuristics/identifiant_ocr_detector.dart';
import 'package:ecluse_redact/src/heuristics/telephone_date_ocr_detector.dart';
import 'package:test/test.dart';

/// P2-846 (reprise, décision 241) : « Il » (pronom) et « l' » (article) sont
/// faits de lettres relues et prolongeaient un numéro étranger ou une date sans
/// année alors que le texte ne contient aucune erreur d'OCR (28 cas de la sonde
/// sur #1327). Les séries de nombres et « Annexe III » restent masquées en
/// trop. Valeurs synthétiques.
void main() {
  const telDate = TelephoneDateOcrDetector();
  const sansLibelle = IdentifiantOcrSansLibelleDetector();

  group('« Il » et « l\' » ne prolongent plus un numéro ni une date', () {
    // Les 18 cas de numéros étrangers (sonde #1327, 3e passage). Les 10 autres
    // cas, des dates sans année, restent masqués comme avant : sans « Il », il
    // ne resterait aucune date et « 12 mars » partirait en clair.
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
    ];

    test('18 cas', () {
      expect(cas, hasLength(18));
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

  group('une date sans année suivie de « Il » reste masquée', () {
    for (final texte in [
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
    ]) {
      test(texte.replaceAll('\n', '⏎'), () {
        expect(telDate.detect(texte), hasLength(1));
      });
    }
  });

  group('une lettre isolée ailleurs est toujours relue', () {
    for (final texte in [
      'Tél +33 (O)6 39 98 12 34',
      'Tél +33 l 99 00 45 67',
      'Née le l/O3/1952',
      'Née le l mars 1952',
      'Née le 12/l/1950',
      'Née le Il mars 1952',
      'Tél +49 30 1234 56 Il svp',
      'Née le 12/05/Il est notée',
      'Née le 12. 05. Il a été vue',
      'Tél +44 20 7946 09 l’après-midi',
    ]) {
      test(texte, () {
        expect(telDate.detect(texte), isNotEmpty);
      });
    }

    test('« Il » dernier groupe devant un verbe : le numéro reste masqué', () {
      for (final texte in [
        'Joindre la famille au O6 39 98 12 Il a sonné.',
        'Tél +33 6 39 98 12 Il reste injoignable',
        'Tél 0033 6 39 98 12 Il rappellera',
      ]) {
        final r = telDate.detect(texte);
        expect(r, hasLength(1), reason: texte);
        expect(r.single.value, endsWith('Il'), reason: texte);
      }
    });

    test('aucun mois n\'est pris pour un verbe', () {
      for (final mois in [
        'janvier', 'février', 'fevrier', 'mars', 'avril', 'mai', 'juin',
        'juillet', 'août', 'aout', 'septembre', 'octobre', 'novembre',
        'décembre', 'decembre', 'janv', 'févr', 'avr', 'juil', 'sept', 'oct',
        'nov', 'déc', //
      ]) {
        expect(telDate.detect('Née le Il $mois 1952'), isNotEmpty,
            reason: mois);
      }
    });
  });

  test('« l’ » collé derrière un numéro n\'est pas sa clé', () {
    expect(sansLibelle.detect('Sur 95 429 176 l’assurance paie.'), isEmpty);
  });

  test('le détecteur à libellé n\'est pas touché', () {
    const d = IdentifiantOcrDetector();
    expect(d.detect('FINESS : O68246289'), isNotEmpty);
  });
}
