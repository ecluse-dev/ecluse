import 'dart:convert';
import 'dart:io';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Le mot voisin d'un prénom n'est pas un morceau du nom (P2-990, mesure de
/// P2-981). Noms fabriqués.
void main() {
  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  test('« Noël » fête, sans autre indice : laissé en clair', () async {
    for (final texte in const [
      'Le secrétariat sera fermé entre Noël et le jour de l’an.',
      'Deux véhicules réservés pour le marché de Noël, départ à 13 h.',
      'CONGÉS DE NOËL : PRIORITÉ À CEUX QUI ONT TRAVAILLÉ.',
    ]) {
      expect(await masque(texte), texte);
    }
  });

  test('une personne nommée Noël reste masquée', () async {
    for (final (texte, nom) in const [
      ('Noël Quorvaux est arrivé.', 'Noël Quorvaux'),
      ('Le repas de Noël Quorvaux est servi.', 'Noël Quorvaux'),
      ('NOËL QUORVAUX EST ARRIVÉ.', 'QUORVAUX'),
      ('M. Noël est arrivé.', 'Noël'),
      ('Appeler Noël ce soir.', 'Noël'),
      ('Le fauteuil de Noël est cassé.', 'Noël'),
      ('Réunion entre Noël et Marie.', 'Noël'),
    ]) {
      expect(await masque(texte), isNot(contains(nom)));
    }
  });

  test('préposition en tête : rendue, le nom reste masqué', () async {
    for (final (avant, nom) in const [
      ('Selon ', 'Didier Poulmarch'),
      ('Avec ', 'Germaine Sivignon'),
      ('Avec ', 'Germaine'),
      ('D’après ', 'Youssef'),
      ('VISITE ASSURÉE PAR ', 'THIERRY GOUDALLE'),
    ]) {
      expect(await masque('$avant$nom, pas de changement.'),
          '$avant[NOM_1], pas de changement.');
    }
  });

  test('étiquette de cellule suivie d’une tabulation', () async {
    expect(await masque('Toilette\tGermaine Sivignon\tfaite'),
        'Toilette\t[NOM_1]\tfaite');
    // Une colonne « Nom » devant une colonne « Prénom » reste masquée.
    expect(
        await masque('Quorvaux\tGermaine\tfaite'), isNot(contains('Quorvaux')));
  });

  test('« Pour » ou « Selon » seul devant un prénom : patronyme possible',
      () async {
    for (final (texte, mot) in const [
      ('Selon Didier.', 'Selon'),
      ('POUR MARIE EST LÀ.', 'POUR'),
      ('AVEC Selon Marie EST LÀ.', 'Selon'),
    ]) {
      expect(await masque(texte), isNot(contains(mot)));
    }
  });

  test('aucun mot écarté sans condition n’est un patronyme de l’INSEE', () {
    final octets =
        File('../ecluse_reference/assets/patronymes_effectifs.tsv.gz')
            .readAsBytesSync();
    String plie(String m) => m
        .toLowerCase()
        .replaceAll(RegExp('[éèêë]'), 'e')
        .replaceAll(RegExp('[àâ]'), 'a')
        .replaceAll('ç', 'c');
    final patronymes = {
      for (final l
          in const LineSplitter().convert(utf8.decode(gzip.decode(octets))))
        if (l.isNotEmpty && !l.startsWith('#')) plie(l.split('\t').first),
    };
    expect(patronymes.length, greaterThan(1000));
    for (final mot in const [
      'avec', 'chez', 'par', 'après', //
      'toilette', 'pansement', 'pesée', 'stagiaire', 'remplaçant',
      'remplaçante', 'kinésithérapie', 'ergothérapie', 'orthophonie',
      'psychomotricité', 'astreinte', 'consultation', 'hospitalisation',
    ]) {
      expect(patronymes, isNot(contains(plie(mot))), reason: mot);
    }
  });
}
