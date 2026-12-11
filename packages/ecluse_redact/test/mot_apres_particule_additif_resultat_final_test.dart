import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_redact/src/prolongation_particule.dart';
import 'package:test/test.dart';

/// 1re reprise de #901 (P2-528, décision 49) : la règle « onze mots non
/// absorbés derrière une particule » doit être additive sur le RÉSULTAT FINAL
/// d'`Ecluse.detect` / `Ecluse.redact` : tout caractère masqué sans elle (main)
/// reste masqué. La sonde du 1er passage comptait 56 régressions : derrière
/// trois particules (« DE LA DE », « VAN DER DE », « DE LA DU ») suivies d'un
/// des onze mots, la 3e particule passait en clair. Textes synthétiques.
/// Chemin mesuré : `Ecluse.detect` et `Ecluse.redact`, ce que reçoit le LLM ;
/// « main » = la même détection avec la règle éteinte.
void main() {
  const mots = [
    'PORTABLE', 'CODE', 'PROFESSION', 'SECU', 'FAX', 'MOBILE', //
    'ABSENCE', 'SEANCE', 'RELEVE', 'CMU', 'AAH', //
  ];
  const chaines = ['DE LA DE', 'VAN DER DE', 'DE LA DU'];
  const debuts = [
    'Dr Paul',
    'M. Paul',
    'Mme Anne',
    'Mme Claire',
    'Patient : Jean',
    'Madame Eva',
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

  /// Invariant : aucun caractère masqué sans la règle n'est lisible dans le
  /// résultat final ; les entités restent triées et disjointes ; la
  /// restauration redonne le texte.
  Future<void> verifieAdditif(String texte) async {
    final tete = await Ecluse.detect(texte);
    final main = await sansRegle528(() => Ecluse.detect(texte));
    final mt = masques(texte, tete);
    final mm = masques(texte, main);
    // Seuls les mots refusés par la règle (et le blanc qui les précède) ont le
    // droit d'être lisibles : c'est son but (l'étiquette reste lisible).
    final permis = List<bool>.filled(texte.length, false);
    final majuscules = texte;
    for (final m in mots) {
      for (final occ in RegExp('(?<=\\s)$m(?![A-Za-z])', caseSensitive: false)
          .allMatches(majuscules)) {
        for (var i = occ.start - 1; i < occ.end; i++) {
          if (i >= 0) permis[i] = true;
        }
      }
    }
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

  group('les 56 régressions de la sonde : trois particules + un des mots', () {
    for (final c in chaines) {
      for (final m in mots) {
        test('$c $m', () async {
          for (final d in debuts) {
            await verifieAdditif('$d $c $m prévu.');
            await verifieAdditif('$d $c $m : 06 12 34 56 78');
          }
          final r = await Ecluse.redact('Mme Anne $c $m prévu.');
          for (final particule in c.split(' ')) {
            expect(r.maskedText, isNot(contains(particule)),
                reason: r.maskedText);
          }
        });
      }
    }
  });

  test('la règle reste active derrière deux particules (gain conservé)',
      () async {
    final r = await Ecluse.redact('Mme Anne DE LA PORTABLE : 06 12 34 56 78');
    expect(r.maskedText, contains('PORTABLE'), reason: r.maskedText);
    final r2 = await Ecluse.redact('Dr Paul VAN DER SEANCE du jour');
    expect(r2.maskedText, contains('SEANCE'), reason: r2.maskedText);
  });

  test('propriété : les empans de main sont inclus dans ceux de la tête',
      () async {
    final alea = Random(20261211);
    const civilites = ['Mme', 'M.', 'Madame', 'Dr', 'Patient :', 'Nom :', ''];
    const prenoms = ['Anne', 'Paul', 'Eva', 'Claire', 'Louis'];
    const particules = [
      'VAN DER', 'DE LA', 'VAN DEN', 'VON DER', 'DE', 'DU', 'DE LA DE', //
      'VAN DER DE', 'DE LA DU', 'LE', 'VAN',
    ];
    const suites = [
      ' prévu.',
      ' : 06 12 34 56 78',
      '\nM. Paul MOREL',
      ', né le 12/03/1950',
      ' et Mme Léa DE LA FONTAINE',
      '',
    ];
    T choix<T>(List<T> l) => l[alea.nextInt(l.length)];
    for (var i = 0; i < 250; i++) {
      final b = StringBuffer();
      if (alea.nextInt(3) == 0) b.write('${choix(suites)} ');
      b.write('${choix(civilites)} ${choix(prenoms)} ${choix(particules)} ');
      final m = choix(mots);
      b.write(alea.nextBool() ? m : m.toLowerCase());
      b.write(choix(suites));
      await verifieAdditif(b.toString());
    }
  });
}
