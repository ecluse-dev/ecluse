import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-188 : un NIR, un IBAN FR ou un RPPS annoncé par un libellé fort («
/// NIR », « N° de sécurité sociale », « numéro SS », « IBAN », « RPPS »)
/// mais dont la clé de contrôle est fausse partait en clair — la règle «
/// clé validée ou rien » (`DECISIONS.md`) vaut pour la détection sans
/// contexte, pas pour un champ que son libellé désigne sans ambiguïté.
///
/// Fixtures reprises des fixtures synthétiques déjà établies dans
/// `ecluse_core` (NIR `185057800608491`, IBAN `FR7630006000011234567890189`,
/// RPPS `10001234565`, toutes à clé valide), avec le dernier chiffre de la
/// clé changé pour obtenir une clé fausse — jamais une valeur réelle.
void main() {
  // P2-1074, seconde règle : un IBAN tronqué sans libellé partait en clair.
  group('P2-1074 : IBAN tronqué sans libellé', () {
    const longueurs = {'FR': 27, 'DE': 22, 'ES': 24, 'BE': 16, 'PT': 25};

    for (final entree in longueurs.entries) {
      test('200 IBAN ${entree.key} : aucun chiffre en clair', () async {
        final alea = Random(1074 + entree.value);
        for (var i = 0; i < 200; i++) {
          final corps =
              List.generate(entree.value - 2, (_) => alea.nextInt(10)).join();
          final complet = '${entree.key}$corps';
          final tronque = complet.substring(0, complet.length - 1 - (i % 2));
          final ecrit = [
            for (var d = 0; d < tronque.length; d += 4)
              tronque.substring(d, min(d + 4, tronque.length)),
          ].join(i % 5 == 0 ? '' : ' ');
          final r = await Ecluse.redact('Virement vers $ecrit Maillard');
          final sortie = r.maskedText.replaceAll(RegExp(r'\[[A-Z]+_\d+\]'), '');
          expect(sortie, isNot(contains(RegExp('[0-9]'))),
              reason: '${entree.key} cas $i');
          expect(r.maskedText, endsWith(' Maillard'),
              reason: '${entree.key} cas $i');
        }
      });
    }

    test('témoins : références et codes, rien de masqué en IBAN', () async {
      const temoins = [
        'Référence FR12 3456 7890 AB12',
        'Article DE12 3456 7890 12',
        'Commande XY12 3456 7890 1234 5678 9012 345',
        'Lot FR12 ABCD EFGH IJKL MNOP QRST U',
        'Norme EN12 3456 2024 et ISO 9001',
        'Code fr76 3000 6000 0112 3456',
        'BE68 BONNE JOURNEE A TOUS',
      ];
      for (final t in temoins) {
        final r = await Ecluse.redact(t);
        expect(r.entities.where((e) => e.type == EntityType.iban), isEmpty,
            reason: t);
      }
    });
  });

  group('témoin positif : libellé fort + clé fausse, masqué', () {
    const cas = {
      'NIR, libellé "NIR"': (
        'NIR 1 85 05 78 006 084 90',
        EntityType.nir,
      ),
      'NIR, "numéro de sécurité sociale"': (
        'Numéro de sécurité sociale : 1 85 05 78 006 084 90.',
        EntityType.nir,
      ),
      'NIR, "N° de sécurité sociale"': (
        'N° de sécurité sociale : 185057800608490',
        EntityType.nir,
      ),
      'NIR, "numéro SS"': (
        'numéro SS 185057800608490',
        EntityType.nir,
      ),
      'IBAN, libellé "IBAN"': (
        'IBAN : FR77 3000 6000 0112 3456 7890 189',
        EntityType.iban,
      ),
      'RPPS, libellé "RPPS"': (
        'RPPS 10001234566',
        EntityType.rpps,
      ),
    };

    for (final entry in cas.entries) {
      test(entry.key, () async {
        final (texte, type) = entry.value;
        final r = await Ecluse.redact(texte);
        expect(r.entities.any((e) => e.type == type), isTrue,
            reason: 'identifiant à clé fausse non masqué : $texte');
        expect(r.mapping.entrees.map((e) => e.$2), isNot(contains(texte)));
        expect(
          r.warnings.any((w) => w.contains('identifiant à clé invalide')),
          isTrue,
        );
        // Jamais la valeur réelle dans l'avertissement.
        for (final w in r.warnings) {
          expect(w, isNot(contains('185057800608490')));
          expect(w, isNot(contains('10001234566')));
        }
      });
    }
  });

  group('témoin négatif : libellé seul ou suivi d\'autre chose, intact', () {
    const phrases = [
      'NIR : non communiqué',
      'IBAN : voir pièce jointe',
      'RPPS : non renseigné',
      'NIR : 450 euros',
      'IBAN : le 12/03/2026',
    ];

    for (final texte in phrases) {
      test(texte, () async {
        final r = await Ecluse.redact(texte);
        expect(r.maskedText, texte);
        expect(r.mapping.isEmpty, isTrue);
      });
    }
  });

  test('clé valide : détecteur strict seul, pas de double masquage', () async {
    final r = await Ecluse.redact(
      'NIR : 1 85 05 78 006 084 91. RPPS 10001234565. '
      'IBAN : FR76 3000 6000 0112 3456 7890 189',
    );
    expect(r.entities.where((e) => e.type == EntityType.nir), hasLength(1));
    expect(r.entities.where((e) => e.type == EntityType.rpps), hasLength(1));
    expect(r.entities.where((e) => e.type == EntityType.iban), hasLength(1));
    expect(
      r.entities.singleWhere((e) => e.type == EntityType.nir).confidence,
      1.0,
    );
    expect(
      r.warnings.any((w) => w.contains('identifiant à clé invalide')),
      isFalse,
    );
  });

  // P2-1074 : derrière « IBAN », un IBAN FR auquel il manque des caractères
  // faisait avaler le début du mot suivant (« [IBAN_1]aillard »).
  group('P2-1074 : IBAN tronqué suivi d’un mot', () {
    // « O », « I » et « l » restent à part : `IdentifiantOcrDetector` les lit
    // comme des chiffres.
    const suites = [
      'Maillard',
      'Quorvaux',
      'Zoé Quorvaux',
      'M. Vautrin',
      'A. Vautrin',
      'Mme Vautrin',
      'Dr Vautrin',
      "D'Aubray",
      'KERVELLA',
      'merci',
    ];

    for (final manquants in [1, 2]) {
      test('200 IBAN, $manquants caractère(s) en moins', () async {
        final alea = Random(1074 + manquants);
        for (var i = 0; i < 200; i++) {
          final bban = List.generate(23, (_) => alea.nextInt(10)).join();
          var reste = 0;
          for (final u in '${bban}152700'.codeUnits) {
            reste = (reste * 10 + u - 0x30) % 97;
          }
          final cle = (98 - reste).toString().padLeft(2, '0');
          final complet = 'FR$cle$bban';
          final tronque = complet.substring(0, complet.length - manquants);
          final ecrit = [
            for (var d = 0; d < tronque.length; d += 4)
              tronque.substring(d, min(d + 4, tronque.length)),
          ].join(i % 5 == 0 ? '' : ' ');
          final suite = suites[i % suites.length];
          final r = await Ecluse.redact('IBAN $ecrit $suite');
          final avant = r.maskedText.split(RegExp(r'\[[A-Z]+_1\]'));
          expect(avant.first, 'IBAN ',
              reason: 'graine ${1074 + manquants}, $i');
          // La suite est intacte, ou remplacée par un jeton de nom : jamais
          // entamée. Et aucun chiffre de l'IBAN ne reste.
          final sortie = r.maskedText
              .replaceFirst(RegExp(r'^IBAN \[(IBAN|IDENTIFIANT)_1\]'), '');
          expect(sortie.startsWith(' '), isTrue, reason: 'cas $i : $suite');
          for (final mot in suite.split(RegExp(r"[ .']"))) {
            if (mot.isEmpty) continue;
            expect(sortie.contains(mot) || sortie.contains('[NOM_'), isTrue,
                reason: 'cas $i : $suite');
          }
          expect(sortie.replaceAll(RegExp(r'\[[A-Z]+_\d+\]'), ''),
              isNot(contains(RegExp('[0-9]'))),
              reason: 'cas $i : $suite');
        }
      });
    }

    test('un mot de deux lettres entièrement pris reste masqué', () async {
      final r = await Ecluse.redact('IBAN FR76 3000 6000 0112 3456 7890 1 Ly');
      expect(r.maskedText, isNot(contains('Ly')));
    });

    test('un IBAN complet à clé fausse reste masqué en entier', () async {
      final r = await Ecluse.redact(
          'IBAN FR77 3000 6000 0112 3456 7890 189 Maillard');
      expect(r.maskedText, 'IBAN [IBAN_1] Maillard');
      expect(r.warnings.any((w) => w.contains('clé invalide')), isTrue);
    });
  });
}
