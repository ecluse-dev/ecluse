import 'dart:convert';
import 'dart:io';

import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-835 (famille F3 de P2-793) : un nom de deux mots, minuscules ou
/// capitales, derrière le verbe « contacter » (« contacter vasseur perrot »)
/// restait en clair quand ni l'un ni l'autre mot n'est un prénom connu : 16 /
/// 400 documents (4,0 %) des corpus `flou_adversarial_minuscules`, `_majuscules`
/// et `_phrase`. Textes synthétiques ; chemin mesuré : `Ecluse.redact` (ce que
/// reçoit le LLM), puis `restore`.
void main() {
  Future<RedactResult> masque(String t) => Ecluse.redact(t);

  group('deux mots derrière « contacter » : masqués, toutes casses', () {
    for (final (texte, restes) in <(String, List<String>)>[
      (
        'le dossier est incomplet. contacter vasseur perrot demain.',
        ['vasseur', 'perrot']
      ),
      (
        'LE DOSSIER EST INCOMPLET. CONTACTER VASSEUR PERROT DEMAIN.',
        ['VASSEUR', 'PERROT']
      ),
      (
        'Le dossier est incomplet. Contacter vasseur perrot demain.',
        ['vasseur', 'perrot']
      ),
      (
        'le dossier est incomplet.\ncontacter souleymane kerlo.',
        ['souleymane', 'kerlo']
      ),
      // Espace insécable et tirets autour de la zone.
      (
        'le dossier est incomplet. contacter\u00a0vasseur perrot demain.',
        ['vasseur', 'perrot']
      ),
      (
        'le dossier est incomplet. contacter vasseur\u00a0perrot demain.',
        ['vasseur', 'perrot']
      ),
      (
        'suivi – contacter vasseur perrot – puis rappeler.',
        ['vasseur', 'perrot']
      ),
      ('contacter vasseur-perrot kerlo demain.', ['vasseur', 'perrot']),
      // Apostrophe typographique et donnée voisine.
      (
        'l’équipe doit contacter vasseur perrot, 25000 besançon.',
        ['vasseur', 'perrot']
      ),
      ('à contacter vasseur perrot au 03 81 00 00 00.', ['vasseur', 'perrot']),
    ]) {
      test(texte.replaceAll('\n', '⏎'), () async {
        final r = await masque(texte);
        for (final reste in restes) {
          expect(r.maskedText, isNot(contains(reste)), reason: texte);
        }
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    }
  });

  group('rien de nouveau masqué quand les deux mots ne sont pas un nom', () {
    for (final texte in [
      'contacter le service social demain.',
      'contacter la famille proche demain.',
      'contacter service juridique demain.',
      'contacter mdph complet demain.',
      'contacter lundi prochain demain.',
      'contacter est prévu demain.',
      'contacter la patiente demain.',
      'contacter presse demain.',
      'il faut contacter samedi matin.',
      // Casse ordinaire : la règle ne joue pas.
      'Il faut contacter le Service Social demain.',
    ]) {
      test(texte, () async {
        final r = await masque(texte);
        expect(r.entities.where((e) => e.type == EntityType.nom), isEmpty,
            reason: texte);
      });
    }
  });

  test('un seul mot derrière « contacter » : règle inchangée', () async {
    final r = await masque('contacter vasseur demain.');
    expect(r.entities.where((e) => e.type == EntityType.nom), isEmpty);
  });

  // Reprise de P2-835 (sonde de #1333 : 46 régressions en capitales). Le mot
  // qui suit la paire (un prénom connu, ou un patronyme fourni) fait partie du
  // nom : il était masqué par la base (« PERROT SOPHIE »), il doit le rester.
  group('le troisième mot du nom n\'est jamais laissé en clair', () {
    for (final (texte, restes) in <(String, List<String>)>[
      ('CONTACTER VASSEUR PERROT SOPHIE', ['VASSEUR', 'PERROT', 'SOPHIE']),
      ('CONTACTER VASSEUR PERROT JEAN.', ['VASSEUR', 'PERROT', 'JEAN']),
      ('CONTACTER ZWINGLI ROCHEBRUNE AMÉLIE', ['ZWINGLI', 'ROCHEBRUNE']),
      ('CONTACTER KERLO GUEZENNEC PAUL', ['KERLO', 'GUEZENNEC', 'PAUL']),
      ('CONTACTER VASSEUR PERROT MARTIN', ['VASSEUR', 'PERROT', 'MARTIN']),
      ('contacter vasseur perrot sophie demain.', ['vasseur', 'sophie']),
      (
        'Le dossier est incomplet. Contacter vasseur perrot sophie demain.',
        ['vasseur', 'perrot', 'sophie']
      ),
      ('contacter vasseur perrot sophie martin demain.', ['vasseur', 'sophie']),
      ('CONTACTER KERLO GUEZENNEC SOPHIE DEMAIN.', ['KERLO', 'GUEZENNEC']),
      (
        'contacter\u00a0vasseur\u00a0perrot sophie, 25000 besançon.',
        ['vasseur', 'perrot', 'sophie']
      ),
    ]) {
      test(texte.replaceAll('\u00a0', '~'), () async {
        final r = await masque(texte);
        for (final reste in restes) {
          expect(r.maskedText, isNot(contains(reste)), reason: texte);
        }
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    }
  });

  group('un titre de fonction reste en clair, le nom derrière est masqué', () {
    for (final (texte, reste) in <(String, String)>[
      ('contacter tuteur vasseur perrot demain.', 'perrot'),
      ('contacter notaire vasseur perrot demain.', 'perrot'),
      ('CONTACTER MÉDECIN VASSEUR PERROT DEMAIN.', 'PERROT'),
      ('contacter avocat kerlo guezennec avant midi.', 'guezennec'),
    ]) {
      test(texte, () async {
        final r = await masque(texte);
        expect(r.maskedText, isNot(contains(reste)), reason: texte);
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    }
  });

  group('mots d\'usage : la paire reste lisible', () {
    for (final texte in [
      'contacter secrétariat médical demain.',
      'contacter équipe mobile demain.',
      'contacter salle commune demain.', // deux homonymes d'usage
      'contacter hdj adultes demain.', // sigle sans voyelle
      'contacter dsi interne demain.',
      'CONTACTER BANQUE ALIMENTAIRE DEMAIN.',
    ]) {
      test(texte, () async {
        final r = await masque(texte);
        expect(r.entities.where((e) => e.type == EntityType.nom), isEmpty,
            reason: texte);
      });
    }
  });

  group('un mot d\'usage homonyme d\'un patronyme ne protège pas la paire', () {
    // Un seul homonyme (« bureau », « maison ») ne suffit pas : « bureau
    // perrot » peut être un nom. Sur-masquage assumé (principe 0).
    for (final texte in [
      'contacter bureau perrot demain.',
      'contacter perrot maison demain.',
    ]) {
      test(texte, () async {
        final r = await masque(texte);
        expect(r.maskedText, isNot(contains('perrot')), reason: texte);
        expect(Ecluse.restore(r.maskedText, r.mapping), texte);
      });
    }
  });

  // Critère INSEE : aucun mot de la liste « un seul suffit » n'est un patronyme
  // du fichier INSEE des noms du dépôt (quel que soit l'effectif) ni un prénom
  // d'au moins 20 naissances ; ceux qui le sont sont dans la liste « deux
  // nécessaires ».
  test('la liste des mots d\'usage sans homonyme ne contient aucun patronyme',
      () {
    String plie(String s) => s
        .toLowerCase()
        .replaceAll(RegExp('[àâä]'), 'a')
        .replaceAll(RegExp('[éèêë]'), 'e')
        .replaceAll(RegExp('[îï]'), 'i')
        .replaceAll(RegExp('[ôö]'), 'o')
        .replaceAll(RegExp('[ùûü]'), 'u')
        .replaceAll('ç', 'c')
        .replaceAll('-', ' ');
    final interdits = <String>{};
    const sources = <String, int>{
      'patronymes_effectifs.tsv.gz': 0,
      'first_names_effectifs.tsv.gz': 20,
    };
    for (final MapEntry(key: f, value: seuil) in sources.entries) {
      final octets = File('../ecluse_reference/assets/$f').readAsBytesSync();
      final lignes =
          const LineSplitter().convert(utf8.decode(gzip.decode(octets)));
      expect(lignes.where((l) => !l.startsWith('#')).length, greaterThan(1000));
      for (final l in lignes) {
        if (l.isEmpty || l.startsWith('#')) continue;
        final c = l.split('\t');
        if ((int.tryParse(c[1]) ?? 0) >= seuil) interdits.add(plie(c[0]));
      }
    }
    final sans = NomMinusculesDetector.motsDeContacterSansHomonyme;
    expect([
      for (final m in sans)
        if (interdits.contains(plie(m))) m
    ], isEmpty);
    // Et la liste « deux nécessaires » ne contient que des homonymes.
    final hom = NomMinusculesDetector.motsDeContacterHomonymes;
    expect([
      for (final m in hom)
        if (!interdits.contains(plie(m))) m
    ], isEmpty);
    expect(sans.intersection(hom), isEmpty);
  });
}
