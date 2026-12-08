import 'dart:convert';

import 'package:ecluse_audit/ecluse_audit.dart';
import 'package:test/test.dart';

/// P2-441 : alignement de l'export sur les trois rubriques du modèle d'AIPD de
/// la CNIL (spec `agent/specs/P2-420.md` § 7, décision 80). Journaux
/// entièrement synthétiques : des comptes, des types, des versions, des dates.
final _t0 = DateTime.utc(2026, 10, 25, 16, 59, 41);

List<AuditEntry> _journal(int redacts, {int refus = 0}) {
  final es = <AuditEntry>[];
  void ajoute(AuditOp op, Map<String, int> counts, {AuditReason? reason}) {
    es.add(AuditChain.next(
      previous: es.isEmpty ? null : es.last,
      at: _t0.add(Duration(hours: es.length)),
      engine: 'ecluse_core 0.1.0 [nir,iban]',
      op: op,
      counts: counts,
      reason: reason,
    ));
  }

  for (var i = 0; i < redacts; i++) {
    ajoute(AuditOp.redact, {'nir': 2, 'iban': 1});
  }
  for (var i = 0; i < refus; i++) {
    ajoute(AuditOp.ingestRefused, const {}, reason: AuditReason.pdfImage);
  }
  return es;
}

/// Les six mentions d'avant P2-441, mot pour mot (point 4 du « Fini quand »).
const _sixMentions = [
  'Cet export n\'atteste pas la conformité au RGPD et ne remplace ni un '
      'registre des activités de traitement ni une analyse d\'impact.',
  'Les comptes sont ceux des entités détectées, pas des données présentes : un '
      'type jamais détecté n\'apparaît pas, ce qui ne signifie pas qu\'il n\'a '
      'pas été traité.',
  'Il ne dit rien du traitement après Écluse (fournisseur du LLM, '
      'conservation chez lui).',
  'La vérification de chaîne ne détecte ni la troncature en fin de journal ni '
      'une réécriture complète ; l\'horodatage vient de l\'horloge de '
      'l\'appareil.',
  'Un changement de version du moteur ne change pas les garanties du journal, '
      'mais les détections avant et après ne sont pas comparables.',
  'La nature juridique de ce journal n\'est pas établie (à valider par le '
      'responsable de traitement) : ne pas le publier comme une preuve.',
];

void main() {
  final exports = {
    'plein': AuditExporter.agrege(_journal(6, refus: 5)),
    'vide': AuditExporter.agrege(const []),
    'faible effectif': AuditExporter.agrege(_journal(1)),
  };

  /// Position de chaque titre, dans l'ordre exigé ; échoue si l'un manque.
  List<int> positions(String rendu, List<String> titres) => [
        for (final t in titres)
          () {
            final i = rendu.indexOf(t);
            expect(i, greaterThanOrEqualTo(0), reason: 'titre absent : $t');
            return i;
          }()
      ];

  void enOrdre(List<int> p, String reason) {
    for (var i = 1; i < p.length; i++) {
      expect(p[i], greaterThan(p[i - 1]), reason: reason);
    }
  }

  group('AipdRendu : trois rubriques, toutes les cases dessous', () {
    exports.forEach((nom, x) {
      final rendus = {
        'markdown': AipdRendu.markdown(x),
        'texte': AipdRendu.texte(x),
      };
      rendus.forEach((forme, rendu) {
        test('$nom, $forme : trois titres, puis compléments, puis limites', () {
          final md = forme == 'markdown';
          String h(String t) => md ? '## $t' : t;
          final p = positions(rendu, [
            // La rubrique d'abord après les mentions de tête (titre de
            // l'export et mentions avant le premier titre de rubrique).
            'Matière première pour l\'AIPD',
            h(titreRubriqueContexte),
            h(titreRubriquePrincipes),
            h(titreRubriqueRisques),
            h(titreComplements),
            h('Limites connues'),
          ]);
          enOrdre(p, '$nom $forme');
        });

        test('$nom, $forme : chaque case sous la bonne rubrique', () {
          String t(String s) => s; // les titres de case contiennent le numéro
          final md = forme == 'markdown';
          String h(String s) => md ? '## $s' : s;
          final r1 = rendu.indexOf(h(titreRubriqueContexte));
          final r2 = rendu.indexOf(h(titreRubriquePrincipes));
          final r3 = rendu.indexOf(h(titreRubriqueRisques));
          final r4 = rendu.indexOf(h(titreComplements));
          int pos(String c) {
            final i = rendu.indexOf(t(c));
            expect(i, greaterThanOrEqualTo(0), reason: c);
            return i;
          }

          for (final c in [
            '1.1 Description, finalités, enjeux, responsable',
            '1.1 Référentiels applicables',
            '1.2 Données',
            '1.2 Destinataires',
            '1.2 Durées de conservation [R]',
            '1.2 Processus et supports',
          ]) {
            expect(pos(c), allOf(greaterThan(r1), lessThan(r2)), reason: c);
          }
          for (final c in [
            '2.1 Finalités, fondement',
            '2.1 Minimisation des données',
            '2.1 Qualité des données',
            '2.1 Durées de conservation (traces, journaux)',
            '2.2 Information, consentement, droits',
            '2.2 Sous-traitance, transferts hors UE',
          ]) {
            expect(pos(c), allOf(greaterThan(r2), lessThan(r3)), reason: c);
          }
          for (final c in [
            '3.1 Chiffrement',
            '3.1 Pseudonymisation',
            '3.1 Cloisonnement',
            '3.1 Traçabilité (journalisation)',
            '3.1 Contrôle d\'intégrité',
            '3.1 Autres mesures générales et organisationnelles',
            '3.2 Accès illégitime à des données',
            '3.2 Modification non désirée de données',
            '3.2 Disparition de données',
          ]) {
            expect(pos(c), allOf(greaterThan(r3), lessThan(r4)), reason: c);
          }
          for (final c in [
            'Plan d\'action',
            'Avis du DPO, des personnes concernées',
            'Validation formelle',
          ]) {
            expect(pos(c), greaterThan(r4), reason: c);
          }
        });
      });
    });

    test('le quatrième bloc n\'a ni numéro de rubrique ni titre de la CNIL',
        () {
      final md = AipdRendu.markdown(exports['plein']!);
      expect(md, contains('## $titreComplements'));
      expect(md, isNot(contains('4.1 ')));
      expect(md, isNot(contains('4.2 ')));
      expect(titresRubriques, hasLength(3));
      expect(titresRubriques, isNot(contains(titreComplements)));
    });

    test('mentions de tête et titre « matière première » avant la rubrique 1',
        () {
      for (final x in exports.values) {
        final md = AipdRendu.markdown(x);
        final r1 = md.indexOf('## $titreRubriqueContexte');
        expect(md.indexOf('Matière première pour l\'AIPD'), lessThan(r1));
        for (final m in [...x.mentions, mentionAlignement]) {
          expect(md.indexOf(m), allOf(greaterThanOrEqualTo(0), lessThan(r1)),
              reason: m);
        }
      }
    });

    test('aucune rubrique ne se dit complète, renseignée ou notée', () {
      for (final x in exports.values) {
        final rendu =
            (AipdRendu.markdown(x) + AipdRendu.texte(x)).toLowerCase();
        for (final mot in ['rubrique complète', 'renseignée', 'score']) {
          expect(rendu, isNot(contains(mot)), reason: mot);
        }
      }
    });
  });

  group('référence au modèle de la CNIL', () {
    test('sans millésime, avec le titre et la date de consultation', () {
      for (final x in exports.values) {
        for (final rendu in [AipdRendu.markdown(x), AipdRendu.texte(x)]) {
          expect(rendu, contains(referenceModeleCnil));
          expect(rendu, isNot(contains('(2018)')));
          expect(rendu, isNot(contains('PIA, les modèles')));
          expect(rendu, contains('08/12/2026'));
          expect(rendu, contains('agent/specs/P2-419-reference-cnil.md'));
          expect(rendu, contains(mentionAlignement));
        }
      }
    });

    test('libellés de repérage dits comme tels, aucune description de case',
        () {
      expect(legendeAipd, contains('libellés de repérage'));
      for (final x in exports.values) {
        expect(AipdRendu.markdown(x), contains(legendeAipd));
      }
    });
  });

  group('mention de la décision 73 : une constante, quatre sorties', () {
    final x = exports['plein']!;
    test(
        'constante : aucune valeur tirée des textes, nombres de l\'application',
        () {
      expect(
          mentionValeursEtNombres,
          contains('aucune valeur tirée des textes'
              .replaceFirst('aucune', 'Aucune')));
      expect(mentionValeursEtNombres, contains('que l\'application a écrits'));
      expect(mentionValeursEtNombres,
          contains('canaux numériques composables du journal d\'audit'));
      expect(mentionValeursEtNombres,
          isNot(contains('à valider par le responsable de traitement')));
    });

    test('AipdRendu (markdown et texte)', () {
      for (final e in exports.values) {
        expect(AipdRendu.markdown(e), contains(mentionValeursEtNombres));
        expect(AipdRendu.texte(e), contains(mentionValeursEtNombres));
      }
    });

    test('toTexte()', () {
      for (final e in exports.values) {
        expect(e.toTexte(), contains(mentionValeursEtNombres));
      }
    });

    test('toJson() via mentionsAudit, version 3', () {
      expect(mentionsAudit, contains(mentionValeursEtNombres));
      for (final e in exports.values) {
        final json = e.toJson();
        expect(json['version'], 3);
        expect(json['mentions'] as List, contains(mentionValeursEtNombres));
        expect(jsonEncode(json), contains('canaux numériques composables'));
      }
    });

    test('pied du rapport DPO', () {
      final html = RapportDpo.html(x).replaceAll('&#39;', '\'');
      final pied = html.substring(html.indexOf('<footer>'));
      expect(pied, contains(mentionValeursEtNombres));
    });

    test('plus dans la case « Durées de conservation (traces, journaux) »', () {
      for (final e in exports.values) {
        final md = AipdRendu.markdown(e);
        final debut =
            md.indexOf('### 2.1 Durées de conservation (traces, journaux)');
        final fin = md.indexOf('\n### ', debut + 1);
        final c = md.substring(debut, fin);
        expect(c, isNot(contains('canaux numériques')));
        expect(c, contains('Durée de conservation : case vide'));
      }
    });
  });

  group('mentions existantes', () {
    test('les six sont présentes, mot pour mot, dans toutes les sorties', () {
      for (final e in exports.values) {
        for (final m in _sixMentions) {
          expect(e.mentions, contains(m));
          expect(e.toTexte(), contains(m));
          expect(AipdRendu.markdown(e), contains(m));
          expect(AipdRendu.texte(e), contains(m));
          expect(e.toJson()['mentions'] as List, contains(m));
        }
      }
    });
  });

  group('toTexte() : court, aligné, honnête', () {
    test('trois titres dans l\'ordre, une ligne « hors journal » chacun', () {
      for (final e in exports.values) {
        final t = e.toTexte();
        enOrdre(positions(t, titresRubriques), 'toTexte');
        expect(horsJournal.allMatches(t), hasLength(3));
        for (final r in titresRubriques) {
          expect(t, contains('$horsJournal ${horsJournalParRubrique[r]}'));
        }
        expect(
            t,
            contains('Export du journal d\'audit Écluse (matière '
                'première, pas un registre)'));
        expect(t, contains('AipdRendu'));
      }
    });

    test('chaque fait sous sa rubrique', () {
      final t = exports['plein']!.toTexte();
      final r1 = t.indexOf(titreRubriqueContexte);
      final r2 = t.indexOf(titreRubriquePrincipes);
      final r3 = t.indexOf(titreRubriqueRisques);
      expect(t.indexOf('Appels :'), allOf(greaterThan(r1), lessThan(r2)));
      expect(t.indexOf('nir : 12'), allOf(greaterThan(r1), lessThan(r2)));
      expect(t.indexOf('pdf_image : 5'), allOf(greaterThan(r2), lessThan(r3)));
      expect(t.indexOf('Moteurs'), greaterThan(r3));
      expect(t.indexOf('Chaîne :'), greaterThan(r3));
    });

    test('court : bien moins long que le rendu AIPD', () {
      for (final e in exports.values) {
        expect(e.toTexte().length,
            lessThan(AipdRendu.texte(e).length ~/ 2 + 1500));
      }
    });
  });

  group('vocabulaire et reformulations prudentes', () {
    test('versionTextesAipd vaut 2', () {
      expect(versionTextesAipd, 2);
      expect(AipdRendu.markdown(exports['plein']!),
          contains('Textes types : version 2'));
    });

    test('« appels » partout : le mot « entrées » n\'est plus un compte', () {
      for (final e in exports.values) {
        for (final rendu in [
          AipdRendu.markdown(e),
          AipdRendu.texte(e),
          e.toTexte()
        ]) {
          expect(rendu, isNot(contains('Entrées :')));
          expect(rendu, isNot(contains('Entrées sur la période')));
          expect(rendu, isNot(contains('Entrées par opération')));
        }
      }
      final md = AipdRendu.markdown(exports['plein']!);
      expect(md, contains('Appels : 11'));
      expect(md, contains('Appels par opération'));
      expect(md, contains('Appels sur la période : 11'));
    });

    test('sas au conditionnel, journal = appels à Écluse, pas envois au LLM',
        () {
      final md = AipdRendu.markdown(exports['plein']!);
      expect(md, isNot(contains('seul le texte masqué part vers le LLM')));
      expect(
          md, contains('lorsque l\'application passe ses textes par Écluse'));
      expect(md, contains('des appels à Écluse, pas des envois au LLM'));
      expect(
          md, contains('Lorsque l\'application utilise un état par dossier'));
    });

    test('chiffrement : « non fourni par Écluse », plus « sans objet »', () {
      final md = AipdRendu.markdown(exports['plein']!);
      expect(md.toLowerCase(), isNot(contains('sans objet')));
      expect(md, contains('Non fourni par Écluse'));
      expect(md, contains('relève de l\'application'));
    });

    test('accès illégitime : ce qu\'un accès révèle, rien sur la vraisemblance',
        () {
      final md = AipdRendu.markdown(exports['plein']!);
      expect(md, isNot(contains('réduit la gravité')));
      expect(
          md,
          contains('réduit ce qu\'un accès au texte envoyé révèle, pour les '
              'seules données détectées'));
      expect(md.toLowerCase(), isNot(contains('vraisemblance')));
    });

    test('traçabilité : seuls les appels journalisés sont comptés', () {
      final md = AipdRendu.markdown(exports['plein']!);
      expect(md, contains('Seuls les appels journalisés sont comptés'));
    });

    test('minimisation : la limite précède les comptes', () {
      final md = AipdRendu.markdown(exports['plein']!);
      final debut = md.indexOf('### 2.1 Minimisation des données');
      final fin = md.indexOf('\n### ', debut + 1);
      final c = md.substring(debut, fin);
      expect(c.indexOf('ce qui n\'est pas détecté part en clair'),
          lessThan(c.indexOf('Refus par code de motif')));
      expect(c.indexOf('ce qui n\'est pas détecté part en clair'),
          lessThan(c.indexOf('nir : 12')));
    });

    test('pseudonymisation : « types détectés », jamais « types couverts »',
        () {
      for (final e in exports.values) {
        expect(AipdRendu.markdown(e).toLowerCase(),
            isNot(contains('types couverts')));
      }
    });

    test('le mot « anonymisation » n\'apparaît dans aucune sortie', () {
      for (final e in exports.values) {
        for (final s in [
          AipdRendu.markdown(e),
          AipdRendu.texte(e),
          e.toTexte(),
          jsonEncode(e.toJson()),
          RapportDpo.html(e),
          ...mentionsAudit,
          mentionValeursEtNombres,
          mentionAlignement,
          referenceModeleCnil,
          legendeAipd,
          ...horsJournalParRubrique.values,
        ]) {
          expect(s.toLowerCase(), isNot(contains('anonymis')));
        }
      }
    });
  });
}
