import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_redact/src/extension_nom.dart';
import 'package:test/test.dart';

/// P2-740 (T5 de la spec P2-735) : contexte K3, le second terme derrière « / »
/// après un NOM déjà retenu. Noms, identifiants et phrases synthétiques ; chemin
/// mesuré : `Ecluse.redact` (ce que reçoit le LLM), jamais le détecteur seul. Les
/// phrases viennent de LIMITES.md (P2-716) et des verdicts de la sonde sur #1155.
void main() {
  Future<RedactResult> avec(String t) => Ecluse.redact(t);
  Future<RedactResult> sans(String t) =>
      sansExtensionNom(ContexteNom.k3, () => Ecluse.redact(t));

  List<bool> masque(String texte, RedactResult r) {
    final m = List<bool>.filled(texte.length, false);
    for (final x in r.entities) {
      for (var i = x.start; i < x.end; i++) {
        m[i] = true;
      }
    }
    return m;
  }

  /// N1 : tout caractère masqué sans la règle l'est avec elle ; la restauration
  /// rend le texte d'origine.
  Future<void> additif(String texte) async {
    final r = await avec(texte);
    final s = await sans(texte);
    final m = masque(texte, r);
    final ms = masque(texte, s);
    for (var i = 0; i < texte.length; i++) {
      if (ms[i]) expect(m[i], isTrue, reason: 'caractère démasqué en $i');
    }
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
  }

  group('K3 : le second terme derrière « / » est masqué', () {
    // (texte, mots qui ne doivent plus rester en clair)
    const cas = <(String, List<String>)>[
      ('dossier de marie brisemotte / delmotte. bilan fait.', ['delmotte']),
      ('dossier de marie brisemotte/delmotte. bilan fait.', ['delmotte']),
      ('dossier de marie brisemotte /delmotte. bilan fait.', ['delmotte']),
      ('dossier de marie brisemotte/ delmotte. bilan fait.', ['delmotte']),
      (
        'dossier de marie brisemotte\u00a0/\u00a0delmotte. bilan fait.',
        ['delmotte']
      ),
      ('DOSSIER DE MARIE BRISEMOTTE / DELMOTTE. BILAN FAIT.', ['DELMOTTE']),
      ('dossier de marie brisemotte / d\'orval. bilan fait.', ['orval']),
      (
        'dossier de marie brisemotte / julien delmotte. bilan fait.',
        ['delmotte']
      ),
      ('à la demande de louis festaine / quentavel ; rappeler.', ['quentavel']),
      ('entretien avec louis festaine/quentavel ce jour.', ['quentavel']),
    ];
    for (final (texte, mots) in cas) {
      test(texte, () async {
        final r = await avec(texte);
        for (final m in mots) {
          expect(r.maskedText.contains(m), isFalse, reason: 'mot en clair');
        }
        await additif(texte);
      });
    }
  });

  group('K3 : un second terme que main masque déjà reste identique', () {
    // Verdict de la sonde sur #1155 : « vasseur / julien chevrier » ; la règle
    // n'en démasque aucun et n'ajoute rien.
    const textes = <String>[
      'le dossier de vasseur / julien chevrier est incomplet',
      'le dossier de julien vasseur / marie perrot est incomplet',
      'à la demande de zoltan orvanec / sophie lorme, tel 06 12 34 56 78',
    ];
    for (final texte in textes) {
      test(texte, () async {
        final a = await avec(texte);
        final s = await sans(texte);
        expect(a.maskedText, s.maskedText);
        await additif(texte);
      });
    }
  });

  group('K3 : ce qui n\'est pas un nom reste en clair (N4)', () {
    const temoins = <String>[
      'dossier de marie brisemotte / mars. bilan fait.',
      'dossier de marie brisemotte / patient. bilan fait.',
      'dossier de marie brisemotte / tuteur. bilan fait.',
      'dossier de marie brisemotte / domicile. bilan fait.',
      'dossier de marie brisemotte / lundi. bilan fait.',
      'dossier de marie brisemotte / ehpad. bilan fait.',
      'dossier de marie brisemotte / joignable. bilan fait.',
      'dossier de marie brisemotte / foyer. bilan fait.',
      'dossier de marie brisemotte / avenue. bilan fait.',
    ];
    for (final texte in temoins) {
      test(texte, () async {
        final a = await avec(texte);
        final s = await sans(texte);
        expect(a.maskedText, s.maskedText);
      });
    }
  });

  group('K3 : formes verbales (D3 de la spec)', () {
    // La règle lit le texte et la liste finale, pas l'ensemble `formesVerbales`
    // de l'application : un verbe conjugué hors du lexique embarqué est avalé
    // avec ou sans cet ensemble. Sur-masquage déclaré (N9), jamais un démasquage.
    const texte = 'dossier de marie brisemotte / conteste. bilan fait.';
    test('le verbe est avalé, avec ou sans l\'ensemble : déclaré (N9)',
        () async {
      for (final f in [
        <String>{},
        {'conteste'}
      ]) {
        final a = await Ecluse.redact(texte, formesVerbales: f);
        expect(a.maskedText.contains('conteste'), isFalse);
        final s = await sansExtensionNom(
            ContexteNom.k3, () => Ecluse.redact(texte, formesVerbales: f));
        expect(s.maskedText.contains('conteste'), isTrue);
      }
      await additif(texte);
    });
  });

  group('K3 : bornes (N4)', () {
    const textes = <String>[
      'dossier de marie brisemotte /\ndelmotte. bilan fait.',
      'dossier de marie brisemotte /\tdelmotte. bilan fait.',
      'dossier de marie brisemotte / « delmotte ». bilan fait.',
      'dossier de marie brisemotte / : delmotte. bilan fait.',
      'dossier de marie brisemotte / , delmotte. bilan fait.',
      'dossier de marie brisemotte / 12. bilan fait.',
    ];
    for (final texte in textes) {
      test(texte.replaceAll('\n', '⏎').replaceAll('\t', '⇥'), () async {
        final a = await avec(texte);
        final s = await sans(texte);
        expect(a.maskedText, s.maskedText);
      });
    }

    test('un seul mot est ajouté, jamais le suivant', () async {
      const texte = 'dossier de marie brisemotte / delmotte quentavel. bilan.';
      final a = await avec(texte);
      final s = await sans(texte);
      expect(a.maskedText.contains('delmotte'), isFalse);
      expect(a.maskedText.contains('quentavel'),
          s.maskedText.contains('quentavel'));
    });
  });

  group('K3 : entités voisines protégées (N5, N6)', () {
    const textes = <String>[
      'dossier de marie brisemotte / delmotte 12 avenue des lilas',
      'dossier de marie brisemotte / delmotte FR7630006000011234567890189',
      'dossier de marie brisemotte / delmotte 06 12 34 56 78',
      'dossier de marie brisemotte / delmotte-esat du val. bilan.',
      'dossier de marie brisemotte / delmotte-avenue des lilas',
      'dossier de marie brisemotte / delmotte@exemple.fr',
      'dossier de marie brisemotte / ab-123-cd',
    ];
    for (final texte in textes) {
      test(texte, () async {
        await additif(texte);
        final a = await avec(texte);
        // Les identifiants voisins gardent leur empan entier.
        for (final e in a.entities) {
          expect(texte.substring(e.start, e.end), e.value);
        }
      });
    }
  });

  group('K3 : mot collé par un trait d\'union à un établissement (N5)', () {
    test(
        '« delmotte-esat du val » : le nom est masqué, l\'établissement garde son empan',
        () async {
      const texte =
          'dossier de marie brisemotte / delmotte-esat du val. bilan.';
      final a = await avec(texte);
      final s = await sans(texte);
      expect(a.maskedText.contains('delmotte'), isFalse);
      final etab = a.entities.where((e) => e.type == EntityType.etablissement);
      final etabMain =
          s.entities.where((e) => e.type == EntityType.etablissement);
      expect([for (final e in etab) (e.start, e.end)],
          [for (final e in etabMain) (e.start, e.end)]);
      await additif(texte);
    });

    test('sans établissement voisin, un mot à trait d\'union est refusé',
        () async {
      const texte = 'dossier de marie brisemotte / delmotte-quentavel. bilan.';
      final a = await avec(texte);
      final s = await sans(texte);
      expect(a.maskedText, s.maskedText);
    });
  });

  group('K3 : N7 et restauration', () {
    test('le mot ajouté n\'est pas un patronyme établi', () async {
      const texte =
          'dossier de marie brisemotte / delmotte. Plus loin : delmotte est venu.';
      final a = await avec(texte);
      final s = await sans(texte);
      // La reprise seule de « delmotte » n'est pas nouvelle : même nombre
      // d'occurrences masquées que ce que main masque, plus le mot ajouté.
      expect(a.maskedText.contains('marie brisemotte'), isFalse);
      expect(Ecluse.restore(a.maskedText, a.mapping), texte);
      expect(s.maskedText.contains('marie brisemotte'), isFalse);
    });

    test('jeton littéral dans le texte', () async {
      const texte = 'dossier de marie brisemotte / delmotte et [NOM_1] cité.';
      final a = await avec(texte);
      expect(Ecluse.restore(a.maskedText, a.mapping), texte);
    });
  });

  group('K3 : la règle éteinte rend main', () {
    test('sans K3, le second terme reste en clair', () async {
      const texte = 'dossier de marie brisemotte / delmotte. bilan fait.';
      final s = await sans(texte);
      expect(s.maskedText.contains('delmotte'), isTrue);
    });

    test('casse ordinaire : rien ne change', () async {
      const texte = 'Dossier de Brisemotte / Delmotte. Bilan fait.';
      final a = await avec(texte);
      final s = await sans(texte);
      expect(a.maskedText, s.maskedText);
    });
  });
}
