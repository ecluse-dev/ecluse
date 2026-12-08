import 'dart:io';

import 'package:ecluse_audit/ecluse_audit.dart';
import 'package:test/test.dart';

/// Rendu par case du gabarit AIPD de la CNIL (P2-329, `agent/specs/P2-97.md`
/// § 3 et § 4). Journal entièrement synthétique : des comptes, des types, des
/// versions et des dates, jamais de texte.
final _t0 = DateTime.utc(2026, 10, 25, 16, 59, 41);

List<AuditEntry> _journalFixe() {
  final es = <AuditEntry>[];
  void ajoute(AuditOp op, Map<String, int> counts,
      {AuditReason? reason, String engine = 'ecluse_core 0.1.0 [nir,iban]'}) {
    es.add(AuditChain.next(
      previous: es.isEmpty ? null : es.last,
      at: _t0.add(Duration(hours: es.length)),
      engine: engine,
      op: op,
      counts: counts,
      reason: reason,
    ));
  }

  for (var i = 0; i < 6; i++) {
    ajoute(AuditOp.redact, {'nir': 2, 'iban': 1});
  }
  ajoute(AuditOp.redact, {'nom': 1},
      engine: 'ecluse_core 0.2.0 [nir,iban,nom]');
  for (var i = 0; i < 5; i++) {
    ajoute(AuditOp.ingestRefused, const {}, reason: AuditReason.pdfImage);
  }
  return es;
}

String _golden(String nom) => File('test/golden/$nom').readAsStringSync();

void main() {
  final fixe = AuditExporter.agrege(_journalFixe());
  final vide = AuditExporter.agrege(const []);

  group('rendu figé', () {
    test('export synthétique fixe : Markdown', () {
      expect(AipdRendu.markdown(fixe), _golden('aipd_fixe.md'));
    });
    test('export synthétique fixe : texte brut', () {
      expect(AipdRendu.texte(fixe), _golden('aipd_fixe.txt'));
    });
    test('journal vide : Markdown', () {
      expect(AipdRendu.markdown(vide), _golden('aipd_vide.md'));
    });
    test('journal vide : texte brut', () {
      expect(AipdRendu.texte(vide), _golden('aipd_vide.txt'));
    });
    test('reproductible : mêmes entrées, mêmes sorties', () {
      expect(AipdRendu.markdown(fixe),
          AipdRendu.markdown(AuditExporter.agrege(_journalFixe())));
    });
  });

  // Les cases de la fiche, dans l'ordre du modèle, avec leur origine. Le bloc
  // « compléments » (plan d'action, avis, validation) n'a pas de numéro : il
  // est vérifié par aipd_rubriques_test.dart.
  const attendues = <(String, String, String)>[
    ('1.2', 'Données', 'E'),
    ('1.2', 'Processus et supports', 'T'),
    ('2.1', 'Minimisation des données', 'E+T'),
    ('2.1', 'Qualité des données', 'T'),
    ('2.1', 'Durées de conservation (traces, journaux)', 'E+R'),
    ('3.1', 'Pseudonymisation', 'E+T'),
    ('3.1', 'Cloisonnement', 'T'),
    ('3.1', 'Traçabilité (journalisation)', 'E'),
    ('3.1', 'Contrôle d\'intégrité', 'E'),
    ('3.2', 'Accès illégitime à des données', 'T'),
    ('3.2', 'Modification non désirée de données', 'T'),
  ];

  /// Texte d'une case : de son titre au titre suivant.
  String caseMd(String rendu, String section, String titre, String orig) {
    final debut = rendu.indexOf('### $section $titre [$orig]');
    expect(debut, greaterThanOrEqualTo(0), reason: '$section $titre');
    final fin = rendu.indexOf('\n### ', debut + 1);
    final fin2 = rendu.indexOf('\n## ', debut + 1);
    final bornes = [fin, fin2].where((i) => i >= 0).toList()..sort();
    return rendu.substring(debut, bornes.isEmpty ? rendu.length : bornes.first);
  }

  group('cases du gabarit', () {
    final md = AipdRendu.markdown(fixe);
    final mdVide = AipdRendu.markdown(vide);

    for (final (section, titre, orig) in attendues) {
      test('$section $titre [$orig] présente, avec un export plein et vide',
          () {
        caseMd(md, section, titre, orig);
        caseMd(mdVide, section, titre, orig);
      });
    }

    test(
        'chaque case T porte la mention « à valider par le responsable de '
        'traitement »', () {
      for (final rendu in [md, mdVide, AipdRendu.texte(fixe)]) {
        final tCases = RegExp(r'\[(?:T|E\+T)\]').allMatches(rendu).length;
        final mentions = 'à valider par le responsable de traitement'
            .allMatches(rendu)
            .length;
        expect(tCases, greaterThan(0));
        // Une mention par case T, plus celle de la mention d'honnêteté de
        // l'export, en tête (« La nature juridique de ce journal n'est pas
        // établie (à valider par le responsable de traitement) », P2-339).
        expect(mentions, tCases + 1);
      }
    });

    test('chaque case R est vide, « au responsable de traitement »', () {
      for (final rendu in [md, mdVide]) {
        final rCases = RegExp(r'\[(?:R|E\+R)\]').allMatches(rendu).length;
        final mentions =
            'au responsable de traitement'.allMatches(rendu).length;
        expect(rCases, greaterThan(0));
        expect(mentions, rCases);
      }
    });

    test('cases E : comptes et types de l\'export', () {
      final donnees = caseMd(md, '1.2', 'Données', 'E');
      expect(donnees, contains('nir : 12'));
      expect(donnees, contains('iban : 6'));
      expect(donnees, contains('nom : moins de 5'));
      final trace = caseMd(md, '3.1', 'Traçabilité (journalisation)', 'E');
      expect(trace, contains('Appels : 12'));
      expect(trace, contains('ingest_refused : 5'));
      final integrite = caseMd(md, '3.1', 'Contrôle d\'intégrité', 'E');
      expect(integrite, contains('intacte sur 12'));
      expect(integrite, contains('troncature'));
      final pseudo = caseMd(md, '3.1', 'Pseudonymisation', 'E+T');
      expect(pseudo, contains('Moteur 2 : ecluse_core 0.2.0'));
      expect(pseudo, contains('a changé 2 fois'));
      final mini = caseMd(md, '2.1', 'Minimisation des données', 'E+T');
      expect(mini, contains('pdf_image : 5'));
    });

    test('chaîne rompue : dite, avec le rang', () {
      final es = _journalFixe();
      final cassee = [es.first, ...es.skip(2)];
      final rendu = AipdRendu.markdown(AuditExporter.agrege(cassee));
      expect(rendu, contains('Chaîne : rompue à l\'entrée 1'));
    });

    test('limites reprises de LIMITES.md et version des textes citées', () {
      expect(md, contains('## Limites connues'));
      for (final l in limitesAipd) {
        expect(md, contains(l));
      }
      expect(md, contains('Textes types : version $versionTextesAipd'));
    });

    test('mentions d\'honnêteté de l\'export en tête, dans les deux rendus',
        () {
      for (final rendu in [md, AipdRendu.texte(fixe), mdVide]) {
        for (final m in fixe.mentions) {
          expect(rendu, contains(m));
        }
      }
    });
  });

  group('journal vide : cases E marquées, non omises', () {
    test('chaque case E, E+T et E+R dit « aucune donnée sur la période »', () {
      final md = AipdRendu.markdown(vide);
      for (final (section, titre, orig) in attendues) {
        final c = caseMd(md, section, titre, orig);
        if (orig.startsWith('E')) {
          expect(c, contains(mentionAucuneDonnee), reason: '$section $titre');
        }
      }
    });

    test('aucun compte inventé dans les cases E', () {
      final md = AipdRendu.markdown(vide);
      final donnees = caseMd(md, '1.2', 'Données', 'E');
      expect(donnees.trim().split('\n').last, '- $mentionAucuneDonnee');
      expect(donnees, isNot(contains(' : ')));
      final trace = caseMd(md, '3.1', 'Traçabilité (journalisation)', 'E');
      expect(trace, isNot(contains('Appels :')));
    });
  });

  group('contenu : mots et valeurs', () {
    final sorties = {
      'markdown plein': AipdRendu.markdown(fixe),
      'texte plein': AipdRendu.texte(fixe),
      'markdown vide': AipdRendu.markdown(vide),
      'texte vide': AipdRendu.texte(vide),
    };

    sorties.forEach((nom, rendu) {
      test('$nom : jamais « anonymisation » (Écluse pseudonymise)', () {
        expect(rendu.toLowerCase(), isNot(contains('anonymis')));
      });
    });

    test('texte brut : aucune syntaxe Markdown', () {
      for (final rendu in [AipdRendu.texte(fixe), AipdRendu.texte(vide)]) {
        expect(rendu, isNot(contains('#')));
        expect(rendu, isNot(contains('`')));
        expect(rendu, isNot(contains('**')));
        for (final ligne in rendu.split('\n')) {
          expect(ligne.startsWith('- '), isFalse, reason: ligne);
        }
      }
    });

    // Non-fuite : une entrée ne porte que des comptes, des types et des
    // versions ; on glisse des sentinelles dans les seuls champs libres
    // (type d'entité, moteur) pour vérifier que le rendu ne reproduit rien
    // d'autre que ce que l'export contient déjà.
    test('rien d\'autre que les champs de l\'export', () {
      final e = AuditChain.next(
        previous: null,
        at: _t0,
        engine: 'ecluse_core 9.9.9 [nir]',
        op: AuditOp.redact,
        counts: const {'nir': 7},
      );
      final x = AuditExporter.agrege([e], seuil: 1);
      final rendu = AipdRendu.markdown(x) + AipdRendu.texte(x);
      for (final jeton in ['nir : 7', 'ecluse_core 9.9.9 [nir]']) {
        expect(rendu, contains(jeton));
      }
      // Pas d'horodatage à la minute au-delà de ce que l'export donne, pas de
      // hachage de chaîne.
      final json = x.toJson();
      expect(json.keys, isNot(contains('hash')));
      expect(rendu, isNot(matches(RegExp(r'[0-9a-f]{32,}'))));
    });

    test('faible effectif : « moins de N » repris tel quel, période au jour',
        () {
      final x = AuditExporter.agrege([
        AuditChain.next(
          previous: null,
          at: _t0,
          engine: 'ecluse_core 0.1.0 [nir]',
          op: AuditOp.redact,
          counts: const {'nir': 1},
        ),
      ]);
      final rendu = AipdRendu.markdown(x);
      expect(rendu, contains('nir : moins de 5'));
      expect(rendu, contains('2026-10-25 (au jour : faible effectif)'));
      expect(rendu, isNot(contains('16:59')));
    });
  });
}
