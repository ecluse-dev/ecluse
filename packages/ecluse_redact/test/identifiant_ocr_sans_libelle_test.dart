import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_redact/src/heuristics/identifiant_ocr_detector.dart';
import 'package:test/test.dart';

/// P2-837 : un FINESS, un RPPS ou un SIREN à clé de Luhn juste, lu avec des
/// lettres d'OCR (« O » ou « o » pour 0, « l » ou « I » pour 1) et **sans
/// libellé**, est masqué (option W de `agent/specs/P2-824.md`, § 3 et § 7).
/// Mesure d'origine : 720 sur 720 en clair sur `main`.
///
/// Toutes les valeurs viennent d'une graine explicite (42) ; les clés sont
/// calculées ici, jamais copiées d'une source réelle.
void main() {
  const detecteur = IdentifiantOcrSansLibelleDetector();

  int cleLuhn(String corps) {
    // Chiffre de contrôle pour que `corps + clé` soit valide (Luhn).
    for (var c = 0; c < 10; c++) {
      if (isLuhnValid('$corps$c')) return c;
    }
    throw StateError('impossible');
  }

  /// [n] chiffres à clé juste, avec au moins un 0 ou un 1 (à abîmer).
  String numero(int n, Random rng, {String prefixe = ''}) {
    while (true) {
      final corps = StringBuffer(prefixe);
      while (corps.length < n - 1) {
        corps.write(rng.nextInt(10));
      }
      final s = '$corps${cleLuhn(corps.toString())}';
      if (s.contains(RegExp('[01]'))) return s;
    }
  }

  /// Remplace au moins un 0 ou un 1 par une lettre d'OCR.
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

  String groupes(String s, List<int> tailles) {
    final morceaux = <String>[];
    var i = 0;
    for (final t in tailles) {
      morceaux.add(s.substring(i, i + t));
      i += t;
    }
    return morceaux.join(' ');
  }

  /// Écriture usuelle (§ 3 de la spec) : collé, 3-3-3 ou 2-3-3-1 pour neuf
  /// chiffres ; collé ou 5-5-1 pour onze.
  String ecriture(String s, Random rng) {
    if (s.length == 9) {
      return switch (rng.nextInt(3)) {
        0 => s,
        1 => groupes(s, [3, 3, 3]),
        _ => groupes(s, [2, 3, 3, 1]),
      };
    }
    return rng.nextBool() ? s : groupes(s, [5, 5, 1]);
  }

  /// Vrai si au moins un caractère non blanc de [valeur] n'est couvert par
  /// aucune entité : la mesure d'origine (« au moins un caractère en clair »),
  /// lue sur les positions, pas sur le texte masqué (un groupe de deux
  /// caractères peut se retrouver dans un nombre voisin).
  bool enClair(String texte, String valeur, List<DetectedEntity> entites) {
    final debut = texte.indexOf(valeur);
    for (var i = debut; i < debut + valeur.length; i++) {
      if (texte[i].trim().isEmpty) continue;
      if (!entites.any((e) => e.start <= i && i < e.end)) return true;
    }
    return false;
  }

  const phrases = [
    'Valeur relevée sur le scan : {v} à vérifier.',
    'Le champ saisi porte {v} dans la case de droite.',
    'Recopié depuis la pièce jointe : {v} puis signature.',
    'Ligne 4 du tableau : {v} (voir annexe).',
  ];

  final types = <String, ({int n, String prefixe})>{
    'RPPS (11)': (n: 11, prefixe: '10'),
    'FINESS (9)': (n: 9, prefixe: ''),
    'SIREN (9)': (n: 9, prefixe: ''),
  };

  group('720 numéros sans libellé, graine 42 (240 par type)', () {
    for (final e in types.entries) {
      test(e.key, () async {
        final rng = Random(42);
        var clair = 0;
        for (var i = 0; i < 240; i++) {
          final brut = numero(e.value.n, rng, prefixe: e.value.prefixe);
          final valeur = ecriture(abime(brut, rng), rng);
          final texte =
              phrases[rng.nextInt(phrases.length)].replaceFirst('{v}', valeur);
          final r = await Ecluse.redact(texte);
          if (enClair(texte, valeur, r.entities)) clair++;
          // La restauration rend le texte d'origine, octet pour octet.
          expect(Ecluse.restore(r.maskedText, r.mapping), texte);
        }
        expect(clair, 0);
      });
    }
  });

  // Douze formes de voisinage (date, nombre, tableau, nom, code postal) : le
  // numéro est lu **même si d'autres nombres le suivent ou le précèdent** (W).
  const voisins = [
    'Pris le 12/03/2024 {v} puis suite.',
    '{v} 12/03/2024 à Besançon.',
    '{v} 25 pages jointes.',
    'Voir 25 pages {v} ci-joint.',
    '{v} 1250 euros.',
    'Dossier 4521 {v}.',
    'Page 3 {v} 17 lignes.',
    'Mme Lambert {v} 25000 Besançon.',
    'Suite : 3 4 5 {v} 6 7.',
    'Tableau : 12 | {v} | 34 |',
    'Le 12 mars 2024, {v}, 30 jours.',
    // P2-846 : trois nombres de trois chiffres ou plus à la suite du numéro
    // en feraient une série (au moins quatre nombres de trois chiffres) :
    // les voisins sont ici de quatre et de trois chiffres.
    'Pièce 12 3450 {v} 6780 901.',
  ];

  group('3 600 numéros avec voisins, graine 42 (100 par forme et par type)',
      () {
    for (final e in types.entries) {
      test(e.key, () async {
        final rng = Random(42);
        var clair = 0;
        for (final forme in voisins) {
          for (var i = 0; i < 100; i++) {
            final brut = numero(e.value.n, rng, prefixe: e.value.prefixe);
            final valeur = ecriture(abime(brut, rng), rng);
            final texte = forme.replaceFirst('{v}', valeur);
            final r = await Ecluse.redact(texte);
            if (enClair(texte, valeur, r.entities)) clair++;
            expect(Ecluse.restore(r.maskedText, r.mapping), texte);
          }
        }
        expect(clair, 0);
      });
    }
  });

  group('détecteur seul', () {
    test('FINESS : type, étendue exacte, valeur d\'origine, confiance basse',
        () {
      // 068246289 est de Luhn juste ; deux zéros lus « O ».
      const texte = 'Relevé : O68246289 puis fin.';
      final r = detecteur.detect(texte);
      expect(r, hasLength(1));
      expect(r.single.type, EntityType.finess);
      expect(r.single.value, 'O68246289');
      expect(texte.substring(r.single.start, r.single.end), r.single.value);
      expect(r.single.confidence, 0.3);
      expect(r.single.provenance, Provenance.lectureOcr);
    });

    test('RPPS (onze) : type rpps', () {
      final r = detecteur.detect('Relevé : 1139O996O38 puis fin.');
      expect(r, hasLength(1));
      expect(r.single.type, EntityType.rpps);
    });

    test('groupe d\'une seule lettre à la fin : la clé fait partie du numéro',
        () {
      // 2-3-3-1 : le dernier groupe est la clé de Luhn, ici un « 1 » lu « I ».
      final rng = Random(7);
      String? trouve;
      while (trouve == null) {
        final corps = '${rng.nextInt(90000000) + 10000000}';
        if (cleLuhn(corps) == 1) trouve = '${corps}1';
      }
      final ecrit =
          groupes(trouve, [2, 3, 3, 1]).replaceFirst(RegExp('1\$'), 'I');
      expect(ecrit, endsWith(' I'));
      final r = detecteur.detect('Relevé : $ecrit puis fin.');
      expect(r, hasLength(1));
      expect(r.single.value, ecrit);
    });

    test('sans lettre d\'OCR : rien (les détecteurs stricts jugent)', () {
      expect(detecteur.detect('Relevé : 068246289 puis fin.'), isEmpty);
    });

    test('clé fausse une fois relu : rien', () {
      expect(detecteur.detect('Relevé : O68246288 puis fin.'), isEmpty);
    });

    test('une autre lettre que O, o, l, I ne relit rien', () {
      expect(detecteur.detect('Relevé : S68246289 puis fin.'), isEmpty);
    });

    test('écriture inhabituelle : rien (4-4-1, séparateurs autres que blancs)',
        () {
      expect(detecteur.detect('Relevé : O682 4628 9 puis fin.'), isEmpty);
      expect(detecteur.detect('Relevé : O68-246-289 puis fin.'), isEmpty);
    });

    test('suite plus longue d\'un seul tenant : jamais une sous-suite', () {
      expect(detecteur.detect('Relevé : 1O68246289 puis fin.'), isEmpty);
    });

    test('fin de ligne : jamais franchie', () {
      expect(detecteur.detect('Relevé : O68\n246 289 puis fin.'), isEmpty);
    });

    test('texte vide ou sans lettre d\'OCR : sortie vide', () {
      expect(detecteur.detect(''), isEmpty);
      expect(detecteur.detect('Aucun nombre ici.'), isEmpty);
    });
  });

  group('règle additive : rien de ce qui est masqué ne perd son masque', () {
    // Cinq phrases voisines de la spec (§ 7), noms et numéros inventés.
    const cas = <String, String>{
      'Madame Lambert 4226Ol815 à Besançon.': '[NOM_1] [FINESS_1] à Besançon.',
      'Virement l639O9963 FR76 3000 6000 0112 3456 7890 189.':
          'Virement [FINESS_1] [IBAN_1].',
      'Né le 12/03/1950 lO308246288 tél 06 39 98 94 66.':
          'Né le [DATE_NAISSANCE_1] [RPPS_1] tél [TELEPHONE_1].',
    };
    cas.forEach((entree, attendu) {
      test(entree, () async {
        final r = await Ecluse.redact(entree);
        expect(r.maskedText, attendu);
        expect(Ecluse.restore(r.maskedText, r.mapping), entree);
      });
    });

    test('l\'établissement voisin garde son masque', () async {
      const texte = 'EHPAD Les Tilleuls O93l86096 25000 Besançon.';
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, isNot(contains('Tilleuls')));
      expect(r.maskedText, isNot(contains('25000')));
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });

    test('l\'avertissement « à vérifier » accompagne la lecture relue',
        () async {
      final r = await Ecluse.redact('Relevé : O68246289 puis fin.');
      expect(r.warnings, isNotEmpty);
    });
  });

  group('témoins : mots et nombres ordinaires, aucun masquage nouveau', () {
    const temoins = [
      'Prise d\'Iode à 8 h.',
      'Examen Oral le 12 mars.',
      'Salle O1 puis salle l2.',
      'Lot OL10-IO1 reçu, contrôle visuel : OK.',
      'Tableau des salles : IO1, IO2, OI3, lO4, Il5, lI6.',
      'Planning : L1 O0 I1 l0 o1 (lettres et chiffres alternés).',
      'Le protocole OLLI prévoit 10 minutes puis 1 heure de repos.',
    ];
    for (final t in temoins) {
      test(t, () async {
        expect(detecteur.detect(t), isEmpty);
        final r = await Ecluse.redact(t);
        expect(r.maskedText, t);
      });
    }
  });
}
