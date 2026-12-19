import 'dart:io';
import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_redact/src/extension_nom.dart';
import 'package:test/test.dart';

/// P2-737 (T2 de la spec P2-735) : socle de l'extension d'un nom. Aucun
/// contexte n'est actif en production ; les règles ci-dessous n'existent que
/// dans ce fichier de test, pour exercer le mécanisme (N1, N5, N6, N7, N12).
/// Textes et noms synthétiques ; chemin mesuré : le résultat final d'`Ecluse`.
void main() {
  DetectedEntity e(EntityType t, int d, int f, String texte,
          {double confiance = 0.5}) =>
      DetectedEntity(
          type: t,
          start: d,
          end: f,
          value: texte.substring(d, f),
          confidence: confiance);

  /// Règle d'essai : le mot qui suit, après un blanc, chaque NOM.
  List<AjoutDeNom> motSuivant(String texte, List<DetectedEntity> finales) {
    final sortie = <AjoutDeNom>[];
    for (var i = 0; i < finales.length; i++) {
      final n = finales[i];
      if (n.type != EntityType.nom || n.end >= texte.length) continue;
      if (texte[n.end] != ' ') continue;
      final m = RegExp(r'[^\s.,;:!?()]+').matchAsPrefix(texte, n.end + 1);
      if (m != null) sortie.add(AjoutDeNom(i, m.start, m.end));
    }
    return sortie;
  }

  final Map<ContexteNom, RegleExtension> regle = {ContexteNom.k1: motSuivant};

  List<bool> masques(String texte, List<DetectedEntity> entites) {
    final m = List<bool>.filled(texte.length, false);
    for (final x in entites) {
      for (var i = x.start; i < x.end; i++) {
        m[i] = true;
      }
    }
    return m;
  }

  group('production : aucun contexte actif', () {
    test(
        'K1 et K2 sont les contextes actifs ; un nom hors contexte rend la liste',
        () {
      // P2-738 et P2-739 : K1 et K2 sont les contextes actifs ; K3 reste éteint.
      expect(reglesDeProduction.keys, [ContexteNom.k1, ContexteNom.k2]);
      // Un nom que ni K1 ni K2 ne visent (aucun contexte devant ni derrière).
      const t = 'julien perrot lacombe.';
      final l = [e(EntityType.nom, 0, 13, t)];
      expect(identical(etendreNoms(t, l), l), isTrue);
      expect(identical(extensionNomAdditive(t, l), l), isTrue);
    });

    test('Ecluse.redact rend le même résultat avec chaque clé éteinte',
        () async {
      for (final t in [
        'dossier de julien perrot lacombe, tel 06 12 34 56 78.',
        'Entretien avec Claire Rosneard / Pelriane. Rappeler.',
        'mme claire roset epouse verane',
      ]) {
        final base = await Ecluse.redact(t);
        // K1 (P2-738) et K2 (P2-739) sont actifs : seule la clé du contexte
        // éteint (K3) rend exactement la lecture de base.
        for (final c in [ContexteNom.k3]) {
          final sans = await sansExtensionNom(c, () => Ecluse.redact(t));
          expect(sans.maskedText, base.maskedText);
        }
        expect(Ecluse.restore(base.maskedText, base.mapping), t);
      }
    });
  });

  group('N5 : entités voisines protégées', () {
    test('le NOM n\'absorbe pas un empan voisin : coupé avant lui', () {
      const t = 'dossier de julien perrot malorvin-esat du val.';
      final nom = e(EntityType.nom, 11, 24, t);
      final etab = e(EntityType.etablissement, 33, 45, t);
      final r = extensionNomAdditive(t, [nom, etab], regles: regle);
      expect(r.length, 2);
      expect(r[0].value, 'julien perrot malorvin');
      expect(r[1].start, 33);
      expect(r[1].end, 45);
      expect(r[0].end <= r[1].start, isTrue);
    });

    test('un passage qui commence dans un empan protégé est refusé', () {
      const t = 'julien perrot 25000 vesoul';
      final nom = e(EntityType.nom, 0, 13, t);
      final adr = e(EntityType.adresse, 14, 26, t);
      expect(borneAjout(t, 14, 19, [adr]), isNull);
      final liste = [nom, adr];
      // La règle y propose « 25000 » : refusé, la liste de main est rendue.
      expect(identical(etendreNoms(t, liste, regles: regle), liste), isTrue);
    });

    test('la liste reste triée et disjointe, sans second départage', () {
      const t =
          'dossier de claire rosneard bruaud fr7630006000011234567890189.';
      final nom = e(EntityType.nom, 11, 26, t);
      final iban = e(EntityType.iban, 34, 61, t, confiance: 1);
      final r = extensionNomAdditive(t, [nom, iban], regles: regle);
      for (var i = 1; i < r.length; i++) {
        expect(r[i - 1].end <= r[i].start, isTrue);
      }
      expect(r.last.type, EntityType.iban);
      expect(r.last.start, 34);
    });
  });

  group('N6 : bord de mot', () {
    const base = 'julien perrot ';
    String? admis(String suite, {List<DetectedEntity> protegees = const []}) {
      final t = '$base$suite';
      final m = RegExp(r'[^\s.,;:!?()]+').matchAsPrefix(t, base.length)!;
      final r = borneAjout(t, m.start, m.end, protegees);
      return r == null ? null : t.substring(r.$1, r.$2);
    }

    test('mot simple entouré de blancs ou de ponctuation : admis', () {
      expect(admis('lacombe'), 'lacombe');
      expect(admis('lacombe, suite'), 'lacombe');
      expect(admis('lacombe a appelé'), 'lacombe');
    });

    test('collé à un chiffre ou à un identifiant : refusé', () {
      expect(admis('fr4812345'), isNull);
      expect(admis('ab-123-cd'), isNull);
      expect(admis('lacombe12345678901'), isNull);
      expect(admis('lacombe 48 1234 5678'), isNull);
    });

    test('courriel : refusé', () {
      expect(admis('lacombe@exemple.invalid'), isNull);
      expect(admis('lacombe.dupont'), isNull);
    });

    test('mot à trait d\'union : refusé tant qu\'aucune partie n\'est admise',
        () {
      expect(admis('lacombe-vasseur'), isNull);
      const t = 'julien perrot lacombe-vasseur';
      expect(borneAjout(t, 14, 29, const [], partieAdmise: (p) => p.length > 3),
          (14, 29));
    });

    test('le trait d\'union qui précède un empan protégé est rogné', () {
      const t = 'julien perrot malorvin-esat du val';
      final etab = e(EntityType.etablissement, 23, 34, t);
      expect(borneAjout(t, 14, 27, [etab]), (14, 22));
    });
  });

  group('N1 : additivité (propriété)', () {
    test('aucun caractère masqué sans la règle ne devient lisible', () async {
      final rng = Random(42);
      const prenoms = ['claire', 'julien', 'marie', 'paul', 'sophie'];
      const syl = ['var', 'bel', 'cor', 'dal', 'fer', 'gal', 'lor', 'mar'];
      String nom() => '${syl[rng.nextInt(syl.length)]}ot';
      const voisins = [
        '',
        ' avenue de la gare 25000 vesoul',
        ' fr7630006000011234567890189',
        ' 06 12 34 56 78',
        ' esat du val',
        ' ab-123-cd',
      ];
      for (var i = 0; i < 200; i++) {
        final t = 'dossier de ${prenoms[rng.nextInt(5)]} ${nom()} ${nom()}'
            '${voisins[rng.nextInt(voisins.length)]}.';
        final main = (await Ecluse.redact(t)).entities;
        final tete = extensionNomAdditive(t, main, regles: regle);
        final mm = masques(t, main);
        final mt = masques(t, tete);
        for (var k = 0; k < t.length; k++) {
          if (mm[k] && !mt[k]) fail('caractère démasqué, document $i');
        }
        for (var k = 1; k < tete.length; k++) {
          expect(tete[k - 1].end <= tete[k].start, isTrue);
        }
      }
    });

    test('quand l\'amas ne se recouvre pas, main est gardée en entier', () {
      const t = 'julien perrot lacombe';
      final nom = e(EntityType.nom, 0, 13, t);
      // Règle qui « ajoute » un passage décalé : la tête ne recouvre pas main.
      List<AjoutDeNom> decalee(String texte, List<DetectedEntity> f) =>
          [const AjoutDeNom(0, 14, 21)];
      final tete = etendreNoms(t, [nom], regles: {ContexteNom.k1: decalee});
      expect(tete.single.start, 0);
      expect(tete.single.end, 21);
      final r =
          extensionNomAdditive(t, [nom], regles: {ContexteNom.k1: decalee});
      expect(r.single.start, 0);
      expect(r.single.end, 21);
    });

    test('une règle éteinte par sa clé de zone ne joue pas', () async {
      const t = 'julien perrot lacombe';
      final nom = e(EntityType.nom, 0, 13, t);
      final tete = await sansExtensionNom(
          ContexteNom.k1, () async => etendreNoms(t, [nom], regles: regle));
      expect(tete.single.end, 13);
      final autre = await sansExtensionNom(
          ContexteNom.k2, () async => etendreNoms(t, [nom], regles: regle));
      expect(autre.single.end, 21);
    });
  });

  group('N7 : patronyme établi', () {
    test('la valeur d\'état est celle d\'avant l\'extension', () {
      const t = 'julien perrot lacombe';
      final nom = e(EntityType.nom, 0, 13, t);
      final r = etendreNoms(t, [nom], regles: regle).single;
      expect(r.value, 'julien perrot lacombe');
      expect(valeurPourEtat(r), 'julien perrot');
      expect(NomMinusculesDetector.patronymeEtabli(valeurPourEtat(r), 0.5),
          NomMinusculesDetector.patronymeEtabli(nom.value, 0.5));
      expect(valeurPourEtat(nom), nom.value);
    });

    test('une entité non étendue garde sa valeur', () {
      const t = 'julien perrot';
      final nom = e(EntityType.nom, 0, 13, t);
      expect(valeurPourEtat(nom), 'julien perrot');
    });
  });

  group('N12 : rien de la valeur ne sort', () {
    test('le témoin ne garde que des positions', () {
      const t = 'julien perrot lacombe';
      final nom = e(EntityType.nom, 0, 13, t);
      final temoin = TemoinExtensionNom();
      avecTemoinExtensionNom(
          temoin, () async => etendreNoms(t, [nom], regles: regle));
      expect(temoin.ajouts, isA<List<(int, int)>>());
    });

    test('le témoin enregistre (14, 21) sans le texte', () async {
      const t = 'julien perrot lacombe';
      final nom = e(EntityType.nom, 0, 13, t);
      final temoin = TemoinExtensionNom();
      await avecTemoinExtensionNom(
          temoin, () async => etendreNoms(t, [nom], regles: regle));
      expect(temoin.appliquee, isTrue);
      expect(temoin.ajouts, [(14, 21)]);
    });

    test('le fichier n\'imprime rien et ne lève aucune exception', () {
      // Code seul : les lignes de commentaire peuvent citer ces mots.
      final source = File('lib/src/extension_nom.dart')
          .readAsLinesSync()
          .where((l) => !l.trimLeft().startsWith('//'))
          .join('\n');
      expect(source.contains('print('), isFalse);
      expect(source.contains('throw '), isFalse);
      expect(source.contains('toString'), isFalse);
    });
  });
}
