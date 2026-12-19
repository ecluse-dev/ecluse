import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-772 : une date de naissance dictée en toutes lettres (« née le douze
/// mars mille neuf cent trente-huit ») est masquée comme la date chiffrée.
/// Mesure P2-768 : 0 / 60 masquées, 100 % des caractères de la date en clair
/// sur `Ecluse.redact`. Données synthétiques, graine explicite ; les nombres
/// sont écrits ici indépendamment du détecteur.
const _unites = [
  'zéro', 'un', 'deux', 'trois', 'quatre', 'cinq', 'six', 'sept', 'huit',
  'neuf', 'dix', 'onze', 'douze', 'treize', 'quatorze', 'quinze', 'seize',
  'dix-sept', 'dix-huit', 'dix-neuf', //
];

String enLettres(int n, {String trait = '-'}) {
  if (n < 20) return _unites[n];
  final d = n ~/ 10 * 10;
  final u = n % 10;
  if (n == 80) return 'quatre${trait}vingts';
  const dizaines = {20: 'vingt', 30: 'trente', 40: 'quarante', 50: 'cinquante'};
  if (dizaines.containsKey(d)) {
    if (u == 0) return dizaines[d]!;
    if (u == 1) return '${dizaines[d]!}${trait}et${trait}un';
    return '${dizaines[d]!}$trait${_unites[u]}';
  }
  final base = d >= 80 ? 'quatre${trait}vingt' : 'soixante';
  final r = n - (d >= 80 ? 80 : 60);
  if (r == 0) return base;
  if (r == 1 && d < 80) return '$base${trait}et${trait}un';
  if (r == 11 && d < 80) return '$base${trait}et${trait}onze';
  return '$base$trait${_unites[r]}';
}

String annee(int a, bool mille, {String trait = '-'}) {
  final reste = a % 100;
  final tete = a >= 2000
      ? 'deux mille'
      : (mille ? 'mille neuf cent' : 'dix${trait}neuf cent');
  return reste == 0 ? tete : '$tete ${enLettres(reste, trait: trait)}';
}

const _mois = [
  'janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août',
  'septembre', 'octobre', 'novembre', 'décembre', //
];

/// Aucun mot de la date ne doit rester dans le texte masqué.
Future<void> masquee(String contexte, String date, String apres) async {
  final t = '$contexte $date $apres';
  final r = await Ecluse.redact(t);
  expect(r.maskedText.contains('mille'), isFalse, reason: r.maskedText);
  for (final mot in date.split(RegExp(r'[ -]+'))) {
    expect(r.maskedText.contains(mot), isFalse,
        reason: '« $mot » reste en clair : ${r.maskedText}');
  }
  expect(Ecluse.restore(r.maskedText, r.mapping), t);
}

void main() {
  group('date de naissance dictée derrière son contexte', () {
    test('180 dates tirées (graine 42), trois contextes, deux styles',
        () async {
      final rng = Random(42);
      const contextes = [
        'patiente née le',
        'patient né le',
        'date de naissance'
      ];
      for (var i = 0; i < 180; i++) {
        final jour = 1 + rng.nextInt(28);
        final mois = _mois[rng.nextInt(12)];
        final a = 1930 + rng.nextInt(81);
        final dateJour = jour == 1 ? 'premier' : enLettres(jour);
        final date = '$dateJour $mois ${annee(a, rng.nextBool())}';
        await masquee(contextes[i % 3], date, 'admission ce matin');
      }
    });

    test('formes limites : 31, 30 et un, années rondes, sans trait d\'union',
        () async {
      for (final date in [
        'trente et un décembre mille neuf cent quatre-vingt-dix-neuf',
        'trente-et-un janvier dix-neuf cent',
        'vingt et un août deux mille',
        'deux mars deux mille dix',
        'vingt-huit février mille neuf cent soixante et onze',
        'premier mai deux mille six',
      ]) {
        await masquee('née le', date, 'à Besançon');
      }
    });

    test('contextes voisins : lieu de naissance, deux-points, majuscules',
        () async {
      await masquee('né à Vesoul le', 'douze mars mille neuf cent trente-huit',
          'admis ce matin');
      await masquee('Date de naissance :',
          'douze mars mille neuf cent trente-huit', 'admis ce matin');
      await masquee('NÉE LE', 'DOUZE MARS MILLE NEUF CENT TRENTE-HUIT',
          'ADMISE CE MATIN');
    });

    test('la date dictée est une date de naissance, avec son type', () async {
      const t = 'née le douze mars mille neuf cent trente-huit admission.';
      final r = await Ecluse.redact(t);
      expect(r.maskedText.startsWith('née le [DATE_NAISSANCE'), isTrue,
          reason: r.maskedText);
    });
  });

  group('témoins : rien ne change hors du cas visé', () {
    test('une date dictée sans mot de naissance reste en clair', () async {
      const t = 'rendez-vous le douze mars deux mille vingt-cinq au service.';
      final r = await Ecluse.redact(t);
      expect(r.maskedText.contains('douze mars'), isTrue, reason: r.maskedText);
    });

    test('sans année, ce n\'est pas une date de naissance dictée', () async {
      const t = 'née le douze mars dernier, admission ce matin.';
      final r = await Ecluse.redact(t);
      expect(r.maskedText.contains('douze mars'), isTrue, reason: r.maskedText);
    });

    test('la date dictée ne mange pas le mot qui la suit', () async {
      const t = 'née le douze mars mille neuf cent trente-huit admission.';
      final r = await Ecluse.redact(t);
      expect(r.maskedText.endsWith('admission.'), isTrue, reason: r.maskedText);
    });

    test('un mois qui n\'est pas un mois n\'ouvre rien', () async {
      const t = 'née le douze marsouin mille neuf cent trente-huit.';
      final r = await Ecluse.redact(t);
      expect(r.maskedText.contains('marsouin'), isTrue, reason: r.maskedText);
    });
  });
}
