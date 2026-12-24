import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_redact/src/heuristics/telephone_date_ocr_detector.dart';
import 'package:test/test.dart';

/// P2-826 : un téléphone ou une date de naissance lu avec une lettre d'OCR
/// (« O » ou « o » pour 0, « l » ou « I » pour 1) est masqué derrière son
/// libellé (« Téléphone : », « Date de naissance : ») et dans « né le »,
/// « joindre … au ». Mesure d'origine : § 5 de `agent/specs/P2-824.md`, 500
/// phrases sur 500 laissaient au moins un caractère en clair, par forme.
///
/// Toutes les valeurs sont tirées d'une graine explicite (42) : téléphones de
/// la plage réservée à la fiction (06 39 98 XX XX), dates inventées.
void main() {
  const detecteur = TelephoneDateOcrDetector();

  /// Écrit [chiffres] en remplaçant des 0 et des 1 par des lettres d'OCR, au
  /// moins une fois ; jamais d'autre lettre que celles du § 3 de la spec.
  String abime(String chiffres, Random rng) {
    final positions = [
      for (var i = 0; i < chiffres.length; i++)
        if (chiffres[i] == '0' || chiffres[i] == '1') i
    ];
    final choisies = <int>{positions[rng.nextInt(positions.length)]};
    for (final p in positions) {
      if (rng.nextInt(2) == 0) choisies.add(p);
    }
    final sortie = StringBuffer();
    for (var i = 0; i < chiffres.length; i++) {
      final c = chiffres[i];
      if (!choisies.contains(i)) {
        sortie.write(c);
      } else if (c == '0') {
        sortie.write(rng.nextBool() ? 'O' : 'o');
      } else {
        sortie.write(rng.nextBool() ? 'l' : 'I');
      }
    }
    return sortie.toString();
  }

  String telephone(Random rng) {
    String deux() => rng.nextInt(100).toString().padLeft(2, '0');
    // « 06 39 98 » est la plage réservée à la fiction ; les quatre derniers
    // chiffres sont tirés, avec au moins un 0 ou un 1 à abîmer.
    return '06 39 98 ${deux()} ${deux()}';
  }

  String date(Random rng) {
    final j = 1 + rng.nextInt(28);
    final m = 1 + rng.nextInt(12);
    final a = 1925 + rng.nextInt(81);
    return '${j.toString().padLeft(2, '0')}/${m.toString().padLeft(2, '0')}/$a';
  }

  /// Vrai si l'un des groupes de [valeur] (au moins deux caractères) reste dans
  /// [masque] : « au moins un caractère en clair » de la mesure d'origine.
  bool enClair(String masque, String valeur) {
    for (final g in valeur.split(RegExp(r'[ /]'))) {
      if (g.length >= 2 && masque.contains(g)) return true;
    }
    return false;
  }

  final formes = <String, ({String Function(String) phrase, bool tel})>{
    'Téléphone : ': (phrase: (v) => 'Téléphone : $v', tel: true),
    'Joindre la famille au ': (
      phrase: (v) => 'Joindre la famille au $v pour le suivi.',
      tel: true
    ),
    'Date de naissance : ': (
      phrase: (v) => 'Date de naissance : $v',
      tel: false
    ),
    'Patient né le ': (phrase: (v) => 'Patient né le $v à Vesoul.', tel: false),
  };

  group('500 phrases par forme, graine 42', () {
    for (final entree in formes.entries) {
      test(entree.key.trim(), () async {
        final rng = Random(42);
        var clair = 0;
        for (var i = 0; i < 500; i++) {
          final brut = entree.value.tel ? telephone(rng) : date(rng);
          final valeur = abime(brut, rng);
          final texte = entree.value.phrase(valeur);
          final r = await Ecluse.redact(texte);
          if (enClair(r.maskedText, valeur)) clair++;
          // La restauration rend le texte d'origine, octet pour octet.
          expect(Ecluse.restore(r.maskedText, r.mapping), texte);
        }
        expect(clair, 0);
      });
    }
  });

  group('détecteur seul', () {
    test('téléphone relu : étendue exacte, valeur d\'origine, confiance basse',
        () {
      const texte = 'Téléphone : O6 39 98 l2 O5 puis fin.';
      final r = detecteur.detect(texte);
      expect(r, hasLength(1));
      expect(r.single.type, EntityType.telephone);
      expect(r.single.value, 'O6 39 98 l2 O5');
      expect(texte.substring(r.single.start, r.single.end), r.single.value);
      expect(r.single.confidence, 0.3);
      expect(r.single.provenance, Provenance.lectureOcr);
    });

    test('date de naissance relue : étendue exacte', () {
      const texte = 'Patient né le l2/O3/195O à Vesoul.';
      final r = detecteur.detect(texte);
      expect(r, hasLength(1));
      expect(r.single.type, EntityType.dateNaissance);
      expect(r.single.value, 'l2/O3/195O');
    });

    test('sans lettre d\'OCR : rien (les détecteurs stricts jugent)', () {
      expect(detecteur.detect('Téléphone : 06 39 98 12 05'), isEmpty);
      expect(detecteur.detect('Patient né le 12/03/1950'), isEmpty);
    });

    test('une autre lettre que O, o, l, I ne relit rien', () {
      expect(detecteur.detect('Téléphone : S6 39 98 12 05'), isEmpty);
      expect(detecteur.detect('Patient né le 12/B3/1950'), isEmpty);
    });

    test('sans mot d\'annonce : rien (référence), téléphone comme date', () {
      expect(detecteur.detect('Réf. O6 39 98 l2 O5 du lot.'), isEmpty);
      expect(detecteur.detect('Le l2/O3/195O est férié.'), isEmpty);
    });

    test('mot d\'annonce sur la ligne précédente : pas franchi', () {
      expect(detecteur.detect('Téléphone\nO6 39 98 l2 O5'), isEmpty);
    });

    // Huit chiffres derrière « Téléphone : » : un numéro depuis P2-1052
    // (décision 287). Il restait en clair.
    test('numéro court une fois relu, derrière son libellé : masqué', () {
      expect(detecteur.detect('Téléphone : O6 39 98 l2').map((e) => e.value),
          ['O6 39 98 l2']);
    });
  });

  group('témoins : mots courants à lettres, aucun masquage nouveau', () {
    const temoins = [
      'Prise d\'Iode à 8 h.',
      'Examen Oral le 12 mars.',
      'Téléphone : Il rappellera demain.',
      'Né le Il y a longtemps.',
      'Patient né le matin, Oral normal.',
      'Date de naissance : non renseignée.',
      'Téléphone : OI',
      'Salle O1 puis salle l2.',
      'Dosage O2 à 94 % ; l\'IRM est faite.',
      'Joindre le service au Il faut rappeler.',
    ];
    for (final t in temoins) {
      test(t, () async {
        expect(detecteur.detect(t), isEmpty);
        final r = await Ecluse.redact(t);
        expect(r.maskedText, t);
      });
    }
  });

  group('voisins : rien de ce qui est masqué ne perd son masque', () {
    test('nom, établissement et code postal collés au téléphone relu',
        () async {
      const texte =
          'Madame Lambert, EHPAD Les Tilleuls, 25000 Besançon. Téléphone : '
          'O6 39 98 l2 O5. Dr Martin joint au O6 39 98 O1 l5.';
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, isNot(contains('Lambert')));
      expect(r.maskedText, isNot(contains('Tilleuls')));
      expect(r.maskedText, isNot(contains('25000')));
      expect(r.maskedText, isNot(contains('O6 39')));
      expect(r.maskedText, isNot(contains('O1 l5')));
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });

    test('un avertissement « à vérifier » accompagne la lecture relue',
        () async {
      final r = await Ecluse.redact('Téléphone : O6 39 98 l2 O5');
      expect(r.warnings, isNotEmpty);
    });
  });

  // Rapport de sonde de la PR #1327 : un numéro relu au tout premier caractère
  // du texte faisait lever une `RangeError` (`lastIndexOf('\n', -1)`). Rien
  // ne précède le numéro, donc aucun mot d'annonce : la sortie est celle de
  // `main` (colonne « Base » du rapport), et l'aller-retour réussit.
  group('numéro au tout début du texte (position 0)', () {
    const cas = <String, String>{
      'O6 39 98 l2 O5 (portable)': 'O6 39 98 l2 O5 (portable)',
      'O6 39 98 l2 O5 est son numéro': 'O6 39 98 l2 O5 est son numéro',
      'O6 39 98 l2 O5': 'O6 39 98 l2 O5',
      'O6 39 98 l2 O5 Mme Lambert, 25000 Besançon':
          'O6 39 98 l2 O5 [NOM_1], [ADRESSE_1]',
      'O6 39 98 l2 O5\nMme Camille Lambert': 'O6 39 98 l2 O5\n[NOM_1]',
      'O6 39 98 12 05, fille de M. Morel': 'O6 39 98 12 05, fille de [NOM_1]',
      '+33 6 39 98 l2 O5 Mme Lambert': '+33 6 39 98 l2 O5 [NOM_1]',
      '(O6) 39 98 l2 O5 Mme Lambert': '(O6) 39 98 l2 O5 [NOM_1]',
      'o639981205 M. Morel né le 12/03/1950':
          'o639981205 [NOM_1] né le [DATE_NAISSANCE_1]',
      'O1 O2 O3 O4 O5 sont les lits libres':
          'O1 O2 O3 O4 O5 sont les lits libres',
      'O3 81 22 lO O4 : numéro du lot': 'O3 81 22 lO O4 : numéro du lot',
      'O4 11 22 33 lO facture': 'O4 11 22 33 lO facture',
      'O2-14-15-16-17 lots livrés': 'O2-14-15-16-17 lots livrés',
      'O9 88 77 66 55 est la référence': 'O9 88 77 66 55 est la référence',
    };

    cas.forEach((entree, attendu) {
      test(entree.replaceAll('\n', '⏎'), () async {
        expect(detecteur.detect(entree), isEmpty);
        final r = await Ecluse.redact(entree);
        expect(r.maskedText, attendu);
        expect(Ecluse.restore(r.maskedText, r.mapping), entree);
      });
    });

    test('même numéro après un espace : le mot d\'annonce reste exigé', () {
      expect(detecteur.detect(' O6 39 98 l2 O5'), isEmpty);
      expect(detecteur.detect('Tél O6 39 98 l2 O5'), hasLength(1));
    });
  });

  // Contrôle de reprise : une donnée voisine d'un numéro placé en tête de texte
  // reste masquée (même sortie que `main` pour ces voisins, sans exception).
  group('numéro en tête : les voisins restent masqués', () {
    const cas = <String, String>{
      'O6 39 98 l2 O5 Mme Camille Lambert, EHPAD Les Tilleuls, 25000 Besançon':
          'O6 39 98 l2 O5 [NOM_1], [ETABLISSEMENT_1], [ADRESSE_1]',
      'O6 39 98 l2 O5\nTéléphone : O6 39 98 l2 O5 M. Girard 70000 Vesoul':
          'O6 39 98 l2 O5\nTéléphone : [TELEPHONE_1] [NOM_1] [ADRESSE_1]',
      'o639981205 Clinique Saint-Michel, Dr Martin, 39100 Dole':
          'o639981205 [ETABLISSEMENT_1], Dr [NOM_1], [ADRESSE_1]',
      'O1 O2 O3 O4 O5 Mme Durand Foyer Les Glycines 25000 Besançon':
          'O1 O2 O3 O4 O5 [NOM_1] [ETABLISSEMENT_1] [ADRESSE_1]',
    };

    cas.forEach((entree, attendu) {
      test(entree.replaceAll('\n', '⏎'), () async {
        final r = await Ecluse.redact(entree);
        expect(r.maskedText, attendu);
        expect(Ecluse.restore(r.maskedText, r.mapping), entree);
      });
    });
  });
}
