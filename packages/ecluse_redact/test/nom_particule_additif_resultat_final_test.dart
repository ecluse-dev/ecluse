import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_redact/src/prolongation_particule.dart';
import 'package:test/test.dart';

/// 3e reprise de #868 (P2-489, décision 94) : la prolongation d'un nom à
/// particule multiple en capitales est additive PAR CONSTRUCTION sur le
/// résultat final d'`Ecluse.redact`, sans fenêtre de lecture. La sonde du 3e
/// passage montrait la civilité en clair (`Mme [EMAIL_1]`) dès que l'adresse
/// masquée sortait des 160 caractères de l'ancienne garde (au moins 145
/// espaces, 150 tabulations, ou un libellé de domaine de 152 caractères).
/// Textes synthétiques. Chemin mesuré : `Ecluse.detect` / `Ecluse.redact`, le
/// résultat final que reçoit le LLM ; « main » = la même détection, prolongation
/// éteinte.
void main() {
  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  List<bool> masques(String texte, List<DetectedEntity> entites) {
    final m = List<bool>.filled(texte.length, false);
    for (final e in entites) {
      for (var i = e.start; i < e.end; i++) {
        m[i] = true;
      }
    }
    return m;
  }

  /// Invariant : aucun caractère masqué sans la prolongation (main) n'est
  /// lisible dans le résultat final ; les entités restent triées et disjointes.
  Future<void> verifieAdditif(String texte) async {
    final tete = await Ecluse.detect(texte);
    final main = await sansProlongation(() => Ecluse.detect(texte));
    final mt = masques(texte, tete);
    final mm = masques(texte, main);
    for (var i = 0; i < texte.length; i++) {
      expect(!mm[i] || mt[i], isTrue, reason: 'position $i démasquée');
    }
    for (var i = 1; i < tete.length; i++) {
      expect(tete[i].start >= tete[i - 1].end, isTrue, reason: 'chevauchement');
    }
  }

  String blancs(int n, [String c = ' ']) => List.filled(n, c).join();
  String lettres(int n) => List.filled(n, 'a').join();

  // Les 14 régressions du 3e passage (adresse hors de l'ancienne fenêtre).
  final troisieme = <String>[
    'Mme Anne VAN DER BERG.A${blancs(145)}(at)exemple.fr',
    'Mme Anne VAN DER BERG.A${blancs(150)}(at)exemple.fr',
    'Mme Anne VAN DER BERG.A${blancs(155)}(at)exemple.fr',
    'Mme Anne VAN DER BERG.A${blancs(160)}(at)exemple.fr',
    'Mme Anne VAN DER BERG.A${blancs(200)}(at)exemple.fr',
    'Mme Anne VAN DER BERG.A${blancs(150, '\t')}[at]exemple.fr',
    'Mme Anne VAN DER BERG.A${blancs(160, '\t')}[at]exemple.fr',
    'M. Paul DE LA ROSA${blancs(170)}(arobase) exemple.fr',
    'Madame Eva DE LA MOTTE.P${blancs(80)}${blancs(80, '\t')}(at) exemple.fr',
    'Mme Anne VAN DER BERG.A(at)${lettres(152)}.fr',
    'Mme Anne VAN DER BERG.A(at)${lettres(155)}.fr',
    'Mme Anne VAN DER BERG.A(at)${lettres(160)}.fr',
    'Mme Anne VAN DER BERG.A(at)${lettres(170)}.fr',
    'Mme Anne VAN DER BERG.A(at)${lettres(155)}.exemple.fr écrit.',
  ];

  group('3e passage : la civilité reste masquée, adresse hors de la fenêtre',
      () {
    for (var i = 0; i < troisieme.length; i++) {
      test('cas ${i + 1}', () async {
        final texte = troisieme[i];
        final m = await masque(texte);
        expect(m, isNot(contains('Mme')), reason: m);
        expect(m, isNot(contains('M.')), reason: m);
        expect(m, isNot(contains('Madame')), reason: m);
        expect(m, isNot(contains('Anne')), reason: m);
        expect(m, contains('[EMAIL_'), reason: m);
        await verifieAdditif(texte);
      });
    }
  });

  test('3e passage : sortie identique à main sur le cas 1 (rien de perdu)',
      () async {
    final m =
        await masque('Mme Anne VAN DER BERG.A${blancs(150)}(at)exemple.fr');
    expect(m, '[NOM_1] [EMAIL_1]');
  });

  group('invariant sur les formes des trois passages', () {
    const civilites = ['Mme', 'M.', 'Madame', 'Monsieur', 'Mlle', 'Dr'];
    const formes = [
      '.A@exemple.fr',
      '.A(at)exemple.fr',
      '.A [at] exemple.fr',
      '.A (arobase) exemple.fr',
      '.A[AT]exemple.fr',
      '.A (AT) exemple.fr',
      '.A\t[at]\texemple.fr',
      '-A@exemple.fr',
      '+SOINS@exemple.fr',
      '(at)exemple.fr',
    ];
    for (final c in civilites) {
      for (final f in formes) {
        test('$c … $f', () async {
          await verifieAdditif('$c Anne VAN DER BERG$f écrit.');
          await verifieAdditif('M. Louis Perrin et $c Anne DE LA TOUR$f');
        });
      }
    }
    for (final n in [0, 100, 140, 145, 150, 160, 400]) {
      for (final c in civilites) {
        test('$c … $n blancs avant (at)', () async {
          await verifieAdditif(
              '$c Anne VAN DER BERG.A${blancs(n)}(at)exemple.fr');
          await verifieAdditif(
              '$c Anne DE LA TOUR.A${blancs(n, '\t')}[at] exemple.fr suite');
          await verifieAdditif(
              '$c Eva VAN DER BERG.A(at)${lettres(n)}.fr Mme Léa DE LA ROSA');
        });
      }
    }
  });

  test('sans entité voisine, la prolongation reste appliquée', () async {
    final m = await masque('Mme Anne VAN DER BERG écrit.');
    expect(m, isNot(contains('BERG')), reason: m);
    final texte = 'Mme Anne VAN DER BERG écrit.';
    final tete = await Ecluse.detect(texte);
    final main = await sansProlongation(() => Ecluse.detect(texte));
    expect(tete.first.end > main.first.end, isTrue);
  });

  test('propriété : les empans de main sont inclus dans ceux de la tête',
      () async {
    final alea = Random(20261211);
    const civilites = ['Mme', 'M.', 'Madame', 'Dr', 'Patient :', 'Nom :', ''];
    const prenoms = ['Anne', 'Paul', 'Eva', 'Claire', 'Louis'];
    const particules = ['VAN DER', 'DE LA', 'VAN DEN', 'VON DER', 'DE', 'DU'];
    const patros = ['BERG', 'TOUR', 'ROSA', 'MOTTE', 'HEYDEN', 'FORT'];
    const locales = ['BERG.A', 'anne', 'p.durand', 'ROSA_E', 'x+y'];
    const ats = [
      '@',
      '(at)',
      '[at]',
      '(AT)',
      '[AT]',
      '(arobase)',
      ' [at] ',
      '\t(at)\t',
    ];
    const suites = [
      ' écrit.',
      '\nM. Paul MOREL',
      ', 03 84 00 11 22',
      ' et Mme Léa DE LA FONTAINE',
      ', né le 12/03/1950',
      '',
    ];
    T choix<T>(List<T> l) => l[alea.nextInt(l.length)];
    for (var i = 0; i < 200; i++) {
      final b = StringBuffer();
      if (alea.nextInt(3) == 0) b.write('${choix(suites)} ');
      b.write('${choix(civilites)} ${choix(prenoms)} ${choix(particules)}');
      final deux = alea.nextBool();
      if (deux) b.write(' ${choix(patros)}');
      if (alea.nextInt(3) != 0) {
        final n = alea.nextInt(4) == 0 ? alea.nextInt(260) : alea.nextInt(5);
        final sep = alea.nextBool() ? ' ' : '\t';
        b.write(deux ? '.${choix(locales)}' : ' ${choix(locales)}');
        b.write(blancs(n, sep));
        b.write(choix(ats));
        b.write(alea.nextInt(4) == 0 ? lettres(alea.nextInt(200)) : 'exemple');
        b.write('.fr');
      }
      b.write(choix(suites));
      await verifieAdditif(b.toString());
    }
  });

  group('unionAdditive : cas limites', () {
    DetectedEntity e(int a, int b, [EntityType t = EntityType.nom]) =>
        DetectedEntity(
            type: t,
            start: a,
            end: b,
            value: 'x' * (b - a),
            confidence: 0.9,
            tier: DetectorTier.pattern);

    test('la tête qui recouvre main est gardée', () {
      final r = unionAdditive([e(0, 5)], [e(0, 9)]);
      expect(r.single.end, 9);
    });
    test('la tête qui démasque un caractère de main est écartée', () {
      final r = unionAdditive(
          [e(0, 5, EntityType.nom), e(6, 12, EntityType.email)],
          [e(2, 12, EntityType.email)]);
      expect(r.map((x) => (x.start, x.end)), [(0, 5), (6, 12)]);
    });
    test('main vide : la tête est gardée ; tête vide : main est gardée', () {
      expect(unionAdditive([], [e(3, 4)]).length, 1);
      expect(unionAdditive([e(3, 4)], []).length, 1);
    });
    test('amas disjoints : chacun décidé à part', () {
      final r = unionAdditive([e(0, 5), e(20, 30)], [e(0, 9), e(22, 30)]);
      expect(r.map((x) => (x.start, x.end)), [(0, 9), (20, 30)]);
    });
  });
}
