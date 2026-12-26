import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1218 : « MME MARTIN A MAL DORMI. » devenait « [NOM_1] DORMI. » : la
/// phrase était avalée. Noms inventés ou courants, phrases synthétiques.
void main() {
  Future<String> masque(String t, {Dossier? d}) async =>
      (await Ecluse.redact(t, dossier: d)).maskedText;

  const noms = [
    'MARTIN', 'VAURELEC', 'QUENARDIN', 'BRISSELOT', 'GAUDROUX', //
    'DROUVIER', 'MORVANEC', 'PELVIMARD', 'SCARMOBIN', 'LUCIE MARTIN',
  ];
  const suites = [
    'A MAL DORMI CETTE NUIT.', 'A MAL DORMI.', 'A BIEN DORMI.', //
    'A BIEN MANGÉ.', 'A CHUTÉ.', 'A VOMI CE MATIN.', 'A REFUSÉ.',
    'EST SORTIE.', 'EST TOMBÉE.', 'EST REVENU HIER.', 'EST HOSPITALISÉ.',
    'A PRIS SON TRAITEMENT.', 'A ÉTÉ VUE.', 'N’A RIEN DIT.',
    "N'A PAS DORMI.", 'A SOUILLÉ SES DRAPS.', 'A APPELÉ DEUX FOIS.',
    'EST RESTÉE ALITÉE.', 'A BIEN BU.', 'A MAL VÉCU LA VISITE.',
  ];

  test('200 phrases : la phrase reste lisible, le nom reste masqué', () async {
    var avales = 0;
    for (final nom in noms) {
      for (final suite in suites) {
        final sortie = await masque('MME $nom $suite');
        for (final mot in suite.split(' ')) {
          if (!sortie.contains(mot)) avales++;
        }
        for (final mot in nom.split(' ')) {
          expect(sortie, isNot(contains(mot)), reason: suite);
        }
      }
    }
    // 231 / 630 sur main 393b9397 ; la fiche en demande moitié moins.
    expect(avales, lessThanOrEqualTo(231 ~/ 2));
  });

  test('200 noms de deux mots en capitales : entièrement masqués', () async {
    const premiers = [
      'MARTIN', 'BERNARD', 'DUBOIS', 'ROUSSEL', 'VAURELEC', 'LEFORT', //
      'MARCHAND', 'PICARD', 'CHARPENTIER', 'LUCIE', 'ROSE', 'CLAIRE', 'JEAN',
      'PIERRE', 'GAUDROUX', 'MORVANEC', 'BARBIER', 'MEUNIER', 'LEMOINE', 'ROY',
    ];
    const seconds = [
      'DROUVIER', 'QUORVAUX', 'ANDRÉ', 'BARRÉ', 'CARRÉ', 'MAL', 'BIEN', //
      'DUPRÉ', 'DORMY', 'SORTAIS',
    ];
    final enClair = <String>[];
    for (final a in premiers) {
      for (final b in seconds) {
        for (final suite in const ['.', ' A MAL DORMI.']) {
          final sortie = await masque('MME $a $b$suite');
          // Le patronyme « MAL » appris peut aussi être repris plus loin.
          if (sortie.contains(a) ||
              sortie.startsWith('[NOM_1] $b') ||
              suite == '.' && sortie != '[NOM_1].') {
            enClair.add('MME $a $b$suite -> $sortie');
          }
        }
      }
    }
    expect(enClair, isEmpty);
  });

  test('un nom connu ou titré derrière le participe reste masqué', () async {
    for (final texte in const [
      'MME MARTIN A APPELÉ SA FILLE LUCIE DROUVIER.',
      'MME MARTIN A MAL DORMI. M. QUORVAUX EST PARTI.',
      'MME VAURELEC A REÇU LE DR BRISVEL.',
      'MME MARTIN EST NÉE DROUVIER.',
    ]) {
      final sortie = await masque(texte);
      for (final nom in const ['DROUVIER', 'QUORVAUX', 'BRISVEL']) {
        expect(sortie, isNot(contains(nom)), reason: texte);
      }
    }
  });

  test('patronyme en É ou prénom derrière « A » : rien n’est rendu', () async {
    for (final texte in const [
      'M. DUPONT A ANDRÉ.',
      'M. DUPONT A RENÉ.',
      'MME VAURELEC A MARTIN.',
      'M. DUPONT A DUPRÉ.',
      'M. DUPONT A CARRÉ.',
    ]) {
      expect(await masque(texte), matches(r'^(M\. |MME )?\[NOM_1\]\.$'),
          reason: texte);
    }
  });

  test('dossier : aucun nom démasqué à la pièce suivante', () async {
    for (final nom in noms) {
      final d = Dossier();
      await masque('MME $nom A MAL DORMI.', d: d);
      final sortie = await masque('$nom RAPPELLERA DEMAIN.', d: d);
      expect(sortie, isNot(contains(nom.split(' ').last)), reason: nom);
    }
  });
}
