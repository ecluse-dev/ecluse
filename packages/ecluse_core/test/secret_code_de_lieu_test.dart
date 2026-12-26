// P2-1262 : codes d'accès d'un lieu (porte, portail, entrée, alarme, coffre,
// interphone, boîte à clés). Tout est inventé : valeurs tirées avec la
// graine 1262. Les témoins ont été écrits avant la règle.
import 'dart:math';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:test/test.dart';

/// Vingt formes, `V` = le code.
const formes = [
  'Code de la porte : V',
  'code porte V',
  'Code porte : V (ne pas diffuser).',
  'Code portail : V',
  'Le code du portail est V.',
  'Code alarme : V',
  'Le code de l’alarme est le V.',
  "Code d'entrée : V",
  'CODE ENTRÉE : V',
  'Code interphone V, puis sonner.',
  'La boîte à clés s’ouvre avec le V.',
  'Boîte à clés : V',
  'Boîte à clefs du jardin : V',
  'Code de la boîte à clés : V',
  'Le code du coffre est le V.',
  'Code coffre-fort : V',
  "Code de la porte d'entrée : V",
  'Code porte de la pharmacie = V',
  'Pour info, le code du portail c’est V.',
  'Codes alarme : V',
];

/// Quarante phrases sans code.
const temoins = [
  'Code porte : voir classeur.',
  'Code diagnostic : 4512.',
  'Code postal : 25000.',
  'Code APE 8710A.',
  'Code de la route : article 412.',
  'Le code de la porte a été changé en 2024.',
  'Code alarme à demander au 112.',
  'Code portail communiqué le 12/03/2026.',
  'La porte 214 reste fermée.',
  'Alarme déclenchée à 1430 ce matin.',
  'Portail réparé, facture 45871.',
  'Coffre : 250 € en espèces.',
  'Le coffre contient 1500 euros.',
  'Interphone en panne depuis 15 jours.',
  'La boîte à clés de la chambre 214 est vide.',
  'Boîte à clés achetée en 2025.',
  'La boîte à clés contient 12 clés.',
  'Boîte à clés : voir la maîtresse de maison.',
  'Entrée le 2026-03-12.',
  "Code d'entrée en vigueur en 2025.",
  'Code porte 3 fois erroné.',
  'Code alarme : 24 h sur 24.',
  'Code de la porte : 2 essais possibles.',
  'Code portail : oublié depuis lundi.',
  'Code coffre : néant.',
  'Code interphone : non communiqué.',
  'Porte coupe-feu EI 120 à vérifier.',
  'Entrée de 1200 patients cette année.',
  'Code acte NGAP : AMI 4.',
  'Code produit 4512873 en rupture.',
  "Code de l'urbanisme, article L421-1.",
  'Alarme incendie testée le 03.04.2026.',
  'Porte principale, bâtiment 1250.',
  'Code porte : à changer avant 18h00.',
  'Le code du coffre figure page 112.',
  'Digicode remplacé, budget 850 €.',
  'Code entrée de stock à saisir sous 48 h.',
  'Boîte à lettres n° 452.',
  'Clé 4512 rangée au bureau.',
  'Code porte : 15/20 au dernier contrôle.',
];

void main() {
  const detecteur = SecretDetector();

  /// Cinq codes par forme : 3 à 8 chiffres, parfois une lettre.
  List<(String, String)> cas() {
    final hasard = Random(1262);
    final liste = <(String, String)>[];
    for (var tour = 0; tour < 10; tour++) {
      for (final forme in formes) {
        var code = [
          for (var i = 0; i < 3 + hasard.nextInt(6); i++) hasard.nextInt(10),
        ].join();
        final tirage = hasard.nextInt(6);
        if (tirage == 0) code = 'ABCD'[hasard.nextInt(4)] + code;
        if (tirage == 1) code = '$code${'ABCD'[hasard.nextInt(4)]}';
        liste.add((forme.replaceFirst('V', code), code));
      }
    }
    return liste;
  }

  test('200 codes de lieu : aucun en clair', () async {
    final liste = cas();
    expect(liste, hasLength(200));
    final enClair = <String>[];
    for (final (texte, code) in liste) {
      final debut = texte.lastIndexOf(code);
      final trouves = await detecteur.detect(NormalizedText.identity(texte));
      final masque = trouves.any(
        (e) =>
            e.type == EntityType.secret &&
            e.start <= debut &&
            e.end >= debut + code.length,
      );
      if (!masque) enClair.add(texte);
    }
    expect(enClair, isEmpty, reason: '${enClair.length} / 200 en clair');
  });

  test('200 phrases sans code : aucune masquée', () async {
    final masquees = <String>[];
    for (final avant in ['', 'Vu. ', 'Note : ', 'RAS.\n', '- ']) {
      for (final temoin in temoins) {
        final trouves =
            await detecteur.detect(NormalizedText.identity('$avant$temoin'));
        if (trouves.isNotEmpty) masquees.add('$avant$temoin');
      }
    }
    expect(masquees, isEmpty, reason: '${masquees.length} / 200');
  });

  test('positions : seul le code est masqué', () async {
    const texte = 'Code portail : 45 87 12, merci.';
    final trouves = await detecteur.detect(NormalizedText.identity(texte));
    expect(trouves.single.value, '45 87 12');
    expect(trouves.single.start, texte.indexOf('45'));
    expect(trouves.single.type, EntityType.secret);
  });

  test('le numéro de la porte n’est pas pris pour le code', () async {
    final trouves = await detecteur
        .detect(NormalizedText.identity('Code porte 214 : 4512'));
    expect(trouves.single.value, '4512');
  });
}
