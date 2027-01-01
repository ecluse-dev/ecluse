import 'dart:io';
import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_demo/ecluse_demo.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1617 (`agent/specs/P2-1615.md`, § 2 et 6) : les colonnes « Dans le sas »
/// et « Vers l'IA ». La page est lue sans navigateur ; ce qu'elle suppose du
/// serveur (chaque jeton à la place de sa valeur) est vérifié sur les sept
/// exemples. L'affichage mesuré à 1280 × 800 et 390 × 844 est dit dans la PR.
final class _Temoin implements LlmClient {
  String? recu;

  @override
  Future<String> complete(String maskedText,
      {required String instruction}) async {
    recu = maskedText;
    return maskedText;
  }
}

void main() {
  final html = File('web/index.html').readAsStringSync();

  /// La forme d'un jeton telle que la page la lit.
  final jeton = RegExp(RegExp(r"const FORME_JETON = '([^']+)';")
      .firstMatch(html)![1]!
      .replaceAll(r'\\', r'\'));

  String table() {
    final debut = html.indexOf('const ETIQUETTES_EN_MOTS = {');
    return html.substring(debut, html.indexOf('};', debut));
  }

  Set<String> connus() => {
        for (final m in RegExp(r'\b([A-Z_]+):').allMatches(table())) m[1]!,
      };

  test('chaque sorte de jeton a son étiquette en mots', () {
    for (final type in EntityType.values) {
      expect(connus(), contains(entityTypeLabel(type)), reason: type.name);
    }
    expect(connus(), contains('LITTERAL'));
    expect(table(), contains("NOM: 'Personne'"));
  });

  test('toute sorte de valeur a sa couleur de surlignage', () {
    final debut = html.indexOf('const TYPE_LABELS = {');
    final table = html.substring(debut, html.indexOf('};', debut));
    for (final m in RegExp(r"(\w+): '").allMatches(table)) {
      final classe = m[1]!.toLowerCase();
      expect(html, contains('  .tag-$classe {'), reason: classe);
    }
  });

  test('les deux colonnes sont vidées dès que le texte change', () {
    expect(
        RegExp(r"getElementById\('free-text'\)\.addEventListener\('input', "
                r"\(\) => \{\s*majTexteLong\(\);\s*revientAuDebut\('Texte modifié")
            .hasMatch(html),
        isTrue);
    expect(html, contains('revision++;\n    videColonnes();'));
    expect(
        html, contains('function effaceIngestion() {\n    videColonnes();\n'));
  });

  test('aucune valeur n\'est posée en HTML sans échappement', () {
    expect(html, contains('valeur.textContent = l.valeur;'));
    expect(html, contains("escapeHtml(enMots(m[1], m[2])) + '</strong>';"));
  });

  test(
      'le texte envoyé garde ses jetons, et chacun se lit à la place de sa '
      'valeur', () async {
    final temoin = _Temoin();
    // La numérotation décalée de la démo servie : les jetons ne partent pas
    // de 1, la page les recompte.
    final service = RedactService(temoin, numerotationDecalee: Random(7));
    final textes = [
      for (final s in [...demoSamples, ...exemplesMedicoSocial])
        (s.text, s.instruction),
      // Un jeton et un crochet écrits dans le texte, deux écritures d'un nom.
      (
        'Mme Julie Zorbel est venue, voir [NOM_1] et [ANNEXE_2]. Julie va '
            'bien. M. Paul Vexin aussi.',
        'Résume.'
      ),
    ];
    for (final (texte, consigne) in textes) {
      final r = await service.process(texte, instruction: consigne);
      expect(temoin.recu, r.maskedText);
      expect(temoin.recu, isNot(contains('Personne 1')));

      // La n-ième valeur porte le n-ième jeton hors `[LITTERAL_n]`.
      final poses = [
        for (final m in jeton.allMatches(r.maskedText))
          if (connus().contains(m[1]) && m[1] != 'LITTERAL') m[1],
      ];
      final triees = [...r.entities]
        ..sort((a, b) => a.start.compareTo(b.start));
      expect(poses, [for (final e in triees) entityTypeLabel(e.type)]);
    }
  });
}
