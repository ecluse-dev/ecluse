import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_redact/src/prolongation_particule.dart';
import 'package:test/test.dart';

/// Reprise de #929 (P2-544), même méthode que #868 (décision 94) : la
/// prolongation d'un établissement lu en minuscules ou en capitales est
/// additive sur le RÉSULTAT FINAL d'`Ecluse.redact` : aucun caractère masqué
/// sans elle (« main ») n'est lisible avec elle. Textes synthétiques. Chemin
/// mesuré : `Ecluse.detect`, le résultat final ; « main » = la même détection,
/// prolongation P2-544 éteinte. ⍽ = espace insécable.
void main() {
  List<bool> masques(String texte, List<DetectedEntity> entites) {
    final m = List<bool>.filled(texte.length, false);
    for (final e in entites) {
      for (var i = e.start; i < e.end; i++) {
        m[i] = true;
      }
    }
    return m;
  }

  /// Invariant : rien de masqué sur main n'est lisible ; entités triées et
  /// disjointes ; la restauration rend le texte d'origine.
  Future<void> verifieAdditif(String texte) async {
    final tete = await Ecluse.detect(texte);
    final main = await sansProlongation544(() => Ecluse.detect(texte));
    final mt = masques(texte, tete);
    final mm = masques(texte, main);
    for (var i = 0; i < texte.length; i++) {
      expect(!mm[i] || mt[i], isTrue, reason: 'position $i démasquée : $texte');
    }
    for (var i = 1; i < tete.length; i++) {
      expect(tete[i].start >= tete[i - 1].end, isTrue,
          reason: 'chevauchement : $texte');
    }
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
  }

  const nbsp = ' ';

  test('les 5 cas de la sonde de #929 : additif et nom masqué', () async {
    for (final t in [
      'ehpad entre ognon et marie ferrandou a signé.',
      'elle vit au clinique val${nbsp}jean ferrandou présent.',
      'elle vit au centre la source${nbsp}jean ferrandou présent.',
      'elle vit au hôpital les cèdres${nbsp}jean ferrandou présent.',
      'ELLE VIT AU CENTRE LA SOURCE${nbsp}JEAN FERRANDOU PRÉSENT.',
    ]) {
      await verifieAdditif(t);
      final r = await Ecluse.redact(t);
      expect(r.maskedText.toLowerCase(), isNot(contains('ferrandou')));
    }
  });

  test('sans nom voisin, la prolongation reste appliquée (gain gardé)',
      () async {
    const t = 'elle vit au foyer entre loue et doubs depuis mars.';
    final tete = await Ecluse.detect(t);
    final main = await sansProlongation544(() => Ecluse.detect(t));
    expect(tete.first.end > main.first.end, isTrue);
    final r = await Ecluse.redact(t);
    expect(r.maskedText, isNot(contains('doubs')));
  });

  test('propriété : les caractères masqués par main le sont par la tête',
      () async {
    final alea = Random(20261211);
    const types = [
      'foyer',
      'résidence',
      'clinique',
      'centre',
      'hôpital',
      'ehpad'
    ];
    const cotes = [
      'loue',
      'doubs',
      'ognon',
      'seille',
      'cèdres',
      'la source',
      'val'
    ];
    const prenoms = ['marie', 'jean', 'claire', 'paul', 'anne', 'louis'];
    const noms = ['ferrandou', 'vuillemin', 'bourgeois', 'girardot', 'perrin'];
    const civs = ['', 'madame ', 'm. ', 'dr ', 'nom : ', 'patient : '];
    const suites = [
      '',
      ' depuis mars',
      ', 25000 besançon',
      ' hier soir',
      ' et ses amis'
    ];
    String pick(List<String> l) => l[alea.nextInt(l.length)];
    for (var i = 0; i < 400; i++) {
      final lien = alea.nextBool() ? ' entre ' : ' ';
      final et = alea.nextBool() ? ' et ' : nbsp;
      var t = 'elle vit au ${pick(types)}$lien${pick(cotes)}$et'
          '${alea.nextBool() ? pick(prenoms) : pick(cotes)} '
          '${alea.nextBool() ? pick(noms) : ''}${pick(suites)}. '
          '${pick(civs)}${pick(prenoms)} ${pick(noms)}.';
      if (alea.nextInt(3) == 0) t = t.toUpperCase();
      await verifieAdditif(t);
    }
  }, timeout: const Timeout(Duration(minutes: 5)));
}
