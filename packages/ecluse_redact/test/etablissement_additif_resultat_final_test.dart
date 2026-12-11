import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_redact/src/regle_additive.dart';
import 'package:test/test.dart';

/// 2e reprise de #893 (P2-522, décision 49) : la coupe d'un nom d'établissement
/// devant un mot du récit est additive sur le RÉSULTAT FINAL d'`Ecluse.detect`
/// / `Ecluse.redact`, au dernier niveau. La sonde du 2e passage comptait 55
/// noms de personne en minuscules en clair (« au foyer après ferrandou ce
/// matin. ») et 24 quasi-identifiants (établissements ou communes en
/// minuscules). Textes synthétiques, tout en minuscules (dictée, messagerie).
/// Chemin mesuré : `Ecluse.detect` et `Ecluse.redact`, ce que reçoit le LLM ;
/// « main » = la même détection avec la coupe éteinte.
void main() {
  const types = [
    'foyer', 'clinique', 'ehpad', 'résidence', 'ime', 'maison de retraite', //
  ];
  const mots = [
    'après', 'avant', 'avec', 'chez', 'ensuite', 'hier', 'malgré', 'hormis',
    'entre', //
  ];
  const recits = [
    'la sortie', 'sa famille', 'hier soir', 'deux séjours', 'le week-end', //
    'la visite', 'son admission', 'une semaine', 'le matin', //
  ];
  const noms = [
    'dupraz', 'ferrandou', 'ardoin', 'pelletard', 'marvejol', 'vesoul', //
    'gray', 'lure', 'montbéliard', 'champagnole', 'héricourt', //
  ];
  const lieux = [
    'clinique entre deux lacs', 'résidence avant monts', //
    'résidence après la pluie', 'ehpad hier encore', //
    'ehpad les jardins avant seine', 'foyer bellevue entre monts', //
  ];

  List<bool> masques(String texte, List<DetectedEntity> entites) {
    final m = List<bool>.filled(texte.length, false);
    for (final e in entites) {
      for (var i = e.start; i < e.end; i++) {
        m[i] = true;
      }
    }
    return m;
  }

  /// Récit que la règle a le droit de laisser lisible : éventuellement le type,
  /// le mot, un déterminant et le nom commun du récit (jamais ce qui suit).
  final recit = RegExp(
      '(?:(?:${types.join('|')})\\s+)?(?:${mots.join('|')})\\s+'
      '(?:${recits.join('|')})',
      unicode: true);

  /// Invariant : tout caractère masqué sans la coupe reste masqué dans le
  /// résultat final, sauf le récit (type, mot, suite fermée) lui-même.
  Future<void> verifieAdditif(String texte) async {
    final tete = await Ecluse.detect(texte);
    final main = await sansCoupeRecit522(() => Ecluse.detect(texte));
    final permis = List<bool>.filled(texte.length, false);
    for (final m in recit.allMatches(texte)) {
      for (var i = m.start - 1; i < m.end; i++) {
        if (i >= 0) permis[i] = true;
      }
    }
    final mt = masques(texte, tete);
    final mm = masques(texte, main);
    for (var i = 0; i < texte.length; i++) {
      expect(!mm[i] || mt[i] || permis[i], isTrue,
          reason: 'position $i démasquée dans « $texte »');
    }
    for (var i = 1; i < tete.length; i++) {
      expect(tete[i].start >= tete[i - 1].end, isTrue, reason: 'chevauchement');
    }
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
  }

  group('les 79 régressions de la sonde : nom ou lieu après type + mot', () {
    for (final t in types) {
      for (final w in mots) {
        test('$t $w + nom', () async {
          for (final n in noms) {
            await verifieAdditif('retour au $t $w $n ce soir.');
            await verifieAdditif('elle est au $t $w $n');
            await verifieAdditif('au $t $w $n ce matin.\n$n est revenu.');
          }
        });
      }
    }
    test('noms d\'établissement écrits en minuscules', () async {
      for (final l in lieux) {
        await verifieAdditif('mme lise ardoin vit au $l, 70000 vesoul.');
        await verifieAdditif('retour au $l ce soir.');
        await verifieAdditif(l);
      }
    });
  });

  test('le nom qui suit le récit reste masqué (plus de nom en clair)',
      () async {
    for (final n in ['ferrandou', 'dupraz', 'ardoin']) {
      final r = await Ecluse.redact('au foyer après $n ce matin.');
      expect(r.maskedText, isNot(contains(n)), reason: r.maskedText);
    }
    for (final l in lieux) {
      final r = await Ecluse.redact('retour au $l ce soir.');
      expect(r.maskedText, isNot(contains(l.split(' ').last)),
          reason: r.maskedText);
    }
  });

  test('le gain est conservé : le récit seul reste lisible', () async {
    for (final t in types) {
      for (final m in ['après la sortie', 'hier soir', 'avec sa famille']) {
        final texte = 'il est resté au $t $m.';
        final r = await Ecluse.redact(texte);
        expect(r.maskedText, texte, reason: r.maskedText);
      }
    }
  });

  test('propriété (graine 522) : textes en minuscules', () async {
    final alea = Random(522);
    const debuts = [
      '',
      'mme lise ardoin ',
      'le patient ',
      'elle est ',
      'retour '
    ];
    const fins = [
      ' ce soir.', ' ce matin.', '', ', 06 12 34 56 78', ' à vesoul.', //
      '\nm. paul morel', ', né le 12/03/1950', //
    ];
    T choix<T>(List<T> l) => l[alea.nextInt(l.length)];
    for (var i = 0; i < 400; i++) {
      final b = StringBuffer(choix(debuts));
      b.write('au ${choix(types)} ${choix(mots)} ');
      switch (alea.nextInt(3)) {
        case 0:
          b.write(choix(recits));
          if (alea.nextBool()) b.write(' ${choix(noms)}');
        case 1:
          b.write(choix(noms));
        default:
          b.write('${choix(recits)} ${choix(lieux)}');
      }
      b.write(choix(fins));
      final texte = alea.nextInt(4) == 0
          ? b.toString().replaceAll(' ', ' ')
          : b.toString();
      await verifieAdditif(texte);
    }
  });
}
