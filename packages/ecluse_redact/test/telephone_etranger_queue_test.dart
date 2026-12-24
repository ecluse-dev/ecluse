import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1061 : les deux derniers chiffres d'un numéro étranger restaient en clair
/// devant un nombre (« … 62 12 mars » passait pour une date qui commence à
/// « 62 »). Une date commence à son propre jour, pas au groupe d'avant.
/// Numéros tirés au sort (graine fixe), jamais copiés.
void main() {
  const detector = TelephoneDetector();
  const suites = [
    ' 12 mars',
    ' 12 mars 2026',
    ' 12/03/2026',
    ' 12-03-2026',
    ' 12.03.2026',
    ' 12 03 2026',
    ' 12 12 2026',
    ' 14h30',
    ' 12 personnes',
    ' 12 rue des Lilas',
    '',
    ' merci',
    ' 2 enfants',
    ' 3 au 7 février',
  ];
  // Indicatifs sans longueur imposée.
  const ecritures = [
    '+358 ',
    '+48 ',
    '+351 ',
    '+420 ',
    '+31(0)55 ',
    '+45 ',
    '00 48 ',
  ];

  /// Numéro national de [n] chiffres en groupes de 1 à 3, comme un humain.
  String national(Random r, int n) {
    final b = StringBuffer('${1 + r.nextInt(9)}');
    var groupe = 1;
    var taille = 2 + r.nextInt(2);
    for (var i = 1; i < n; i++) {
      // Jamais de chiffre isolé en fin de numéro.
      if (groupe == taille && i < n - 1) {
        b.write(' ');
        groupe = 0;
        taille = 2 + r.nextInt(2);
      }
      b.write(r.nextInt(10));
      groupe++;
    }
    return b.toString();
  }

  /// [longueur] chiffres derrière l'indicatif, « 55 » de « (0)55 » compris.
  String numeroDe(Random r, int i, int longueur) {
    final tete = ecritures[i % ecritures.length];
    return '$tete${national(r, tete.contains('55') ? longueur - 2 : longueur)}';
  }

  /// Positions des chiffres du numéro que rien ne masque.
  bool enClair(Iterable<DetectedEntity> entites, String texte, int fin) {
    for (var i = 0; i < fin; i++) {
      final c = texte.codeUnitAt(i);
      if (c >= 0x30 &&
          c <= 0x39 &&
          !entites.any((e) => e.start <= i && i < e.end)) {
        return true;
      }
    }
    return false;
  }

  for (var longueur = 7; longueur <= 12; longueur++) {
    test('$longueur chiffres × 14 suites × 200 : numéro entier masqué', () {
      final r = Random(1061 + longueur);
      final fuites = <String, int>{};
      final exemples = <String>[];
      for (final suite in suites) {
        // Reste connu, antérieur (P2-1005) : derrière neuf chiffres ou plus,
        // un groupe d'un ou deux chiffres devant un mot est laissé à ce mot
        // (« … 12 rue »). « merci » n'est pas distingué de « rue ».
        if (suite == ' merci' && longueur >= 10) continue;
        for (var i = 0; i < 200; i++) {
          final numero = numeroDe(r, i, longueur);
          final texte = 'Tél $numero$suite';
          if (enClair(detector.detect(texte), texte, 4 + numero.length)) {
            fuites[suite] = (fuites[suite] ?? 0) + 1;
            if (exemples.length < 5) exemples.add(texte);
          }
        }
      }
      expect(fuites, isEmpty, reason: exemples.join(' | '));
    });
  }

  test('option dates et heures : aucune date ni heure démasquée', () async {
    final r = Random(10610);
    for (final suite in suites) {
      for (var i = 0; i < 40; i++) {
        final numero = numeroDe(r, i, 7 + i % 3);
        final texte = 'Tél $numero$suite';
        final lu = await Ecluse.redact(texte,
            etendu: {FamilleEtendue.dates, FamilleEtendue.heures});
        expect(enClair(lu.entities, texte, 4 + numero.length), isFalse,
            reason: texte);
        // Coïncidence antérieure (vue sur `main`) : la fin du numéro et le
        // jour forment un FINESS, un RPPS ou un NIR, qui prend le jour à la
        // date.
        if (lu.entities.any((e) => !const {
              EntityType.telephone,
              EntityType.date,
              EntityType.heure,
            }.contains(e.type))) {
          continue;
        }
        final seules = await Ecluse.redact('Tél merci$suite',
            etendu: {FamilleEtendue.dates, FamilleEtendue.heures});
        for (final e in seules.entities.where(
            (e) => e.type == EntityType.date || e.type == EntityType.heure)) {
          final decalage = 4 + numero.length - 'Tél merci'.length;
          final masquee = lu.entities.any((o) =>
              o.type == e.type &&
              o.start <= e.start + decalage &&
              e.end + decalage <= o.end);
          expect(masquee, isTrue, reason: texte);
        }
      }
    }
  });
}
