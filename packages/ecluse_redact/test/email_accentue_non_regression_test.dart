import 'dart:convert';
import 'dart:io';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-376 : un courriel à partie locale accentuée (P2-369) ne doit jamais
/// laisser en clair plus que `main` : ni un nom, ni une adresse, ni un IBAN, ni
/// un identifiant ou un secret voisin, ni la fin du courriel.
///
/// `test/data/email_accentue_main.json` garde, pour 1 213 textes synthétiques,
/// la sortie de `Ecluse.redact` sur `main` avant P2-369 (empan du courriel
/// coupé à l'accent) et si `Ecluse.restore` rendait le texte exact. Les textes
/// sont ceux des trois rapports de la sonde sur #671 (213) et les balayages de
/// graine 376 (600, voisins avant et après) et 42 (400). La sortie de la
/// branche doit laisser en clair, en lettres et chiffres, un sous-ensemble de
/// ce que laissait `main` (hors civilités et mots d'étiquette), et restaurer
/// exactement partout où `main` restaurait exactement.
/// Chemin mesuré : `Ecluse.redact` puis `Ecluse.restore`, ce que reçoit le LLM.
final _jeton = RegExp(r'\[[A-Z_]+_\d+\]');
final _etiquette = RegExp(
    r'\b(Mme|Madame|Monsieur|Mlle|Dr|Pr|M|IBAN|Réf|Contact|Suite|Tél)\b');

Map<int, int> _enClair(String masque) {
  final sans = masque.replaceAll(_jeton, '').replaceAll(_etiquette, '');
  final m = <int, int>{};
  for (final r in sans.runes) {
    final c = String.fromCharCode(r);
    if (RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(c)) {
      m[r] = (m[r] ?? 0) + 1;
    }
  }
  return m;
}

void main() {
  final donnees =
      (jsonDecode(File('test/data/email_accentue_main.json').readAsStringSync())
          as List);

  test('1 213 textes : jamais plus en clair que main, restauration exacte',
      () async {
    final pires = <int>[];
    final restaurations = <int>[];
    for (var i = 0; i < donnees.length; i++) {
      final [texte as String, masqueMain as String, okMain as bool] =
          donnees[i] as List;
      final r = await Ecluse.redact(texte);
      final avant = _enClair(masqueMain);
      final apres = _enClair(r.maskedText);
      final pire = apres.entries.any((e) => e.value > (avant[e.key] ?? 0));
      if (pire) pires.add(i);
      if (okMain && Ecluse.restore(r.maskedText, r.mapping) != texte) {
        restaurations.add(i);
      }
    }
    expect(pires, isEmpty, reason: 'textes #$pires');
    expect(restaurations, isEmpty, reason: 'textes #$restaurations');
  });

  // Courriel sans voisin : élargi, entièrement masqué (gain de P2-369).
  const isoles = <String, String>{
    'Contact : léa.morel@exemple.fr': 'Contact : [EMAIL_1]',
    'mailto:léa.morel@exemple.fr': 'mailto:[EMAIL_1]',
    'Écrire à LEFÈVRE.anne@exemple.fr demain': 'Écrire à [EMAIL_1] demain',
    'Contact : pédiatrie@exemple.fr': 'Contact : [EMAIL_1]',
  };
  for (final e in isoles.entries) {
    test('courriel sans voisin entièrement masqué : ${e.key}', () async {
      final r = await Ecluse.redact(e.key);
      expect(r.maskedText, e.value, reason: r.maskedText);
      expect(Ecluse.restore(r.maskedText, r.mapping), e.key);
    });
  }

  // Cas du 3e rapport de la sonde : voisin que l'élargissement faisait passer
  // en clair (IBAN, identifiant de chaîne de connexion).
  const voisins = <String, String>{
    'IBAN FR1005997445815364172152759 JÉRÔME.LÉGER@exemple.fr':
        'IBAN [NOM_1].LÉ[EMAIL_1]',
    'postgres://jérôme:Sécurité2024@db.exemple.fr/base':
        'postgres://[SECRET_1]@db.exemple.fr/base',
    'mysql://jérôme:Sécurité2024@db.exemple.fr/base':
        'mysql://[SECRET_1]@db.exemple.fr/base',
  };
  for (final e in voisins.entries) {
    test('voisin conservé : ${e.key}', () async {
      final r = await Ecluse.redact(e.key);
      expect(r.maskedText, e.value, reason: r.maskedText);
    });
  }
}
