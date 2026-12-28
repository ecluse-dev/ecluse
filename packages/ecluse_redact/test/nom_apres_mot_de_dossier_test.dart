import 'dart:convert';
import 'dart:io';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_reference/ecluse_reference.dart' show normName;
import 'package:test/test.dart';

/// P2-1451, repris par P2-1528 : un patronyme juste derrière « affaire », « succession » ou
/// « divorce » partait en clair. Noms inventés.
void main() {
  for (final (texte, nom) in const [
    ('Point sur l’affaire Zorvanec avant lundi.', 'Zorvanec'),
    ('La succession Quilmarrec est ouverte.', 'Quilmarrec'),
    ('Le divorce Brenholec est prononcé.', 'Brenholec'),
    ('Affaire Tréhovan, audience reportée.', 'Tréhovan'),
    ('AFFAIRE ZORVANEC', 'ZORVANEC'),
    ('Voir affaire\u00A0Zorvanec.', 'Zorvanec'),
    ('La succession  Le Quilmarrec attend.', 'Quilmarrec'),
    ('Affaire Zorvanec Quilmarrec, renvoi.', 'Quilmarrec'),
  ]) {
    test('masqué : $texte', () async {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, isNot(contains(nom)));
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  }

  for (final texte in const [
    'Le divorce par consentement mutuel est simple.',
    'La succession est ouverte, une affaire à suivre.',
    'Affaire Classée sans suite.',
    'Succession Vacante.',
    'Divorce Contentieux en cours.',
    'AFFAIRE CLASSÉE',
    'Succession Internationale.',
    'Affaire\nSuivie par le service.',
    'Succession Héritiers.',
    'Succession Inventaire.',
    'Affaire Nature : bail',
    'Affaire Juridiction : Besançon',
    'Succession Vesoul.',
    'Affaire TTC',
    'AFFAIRE EDF',
    'Affaire de Principe',
    'Chiffre d’affaire Annuel',
    'Affaire du Parc',
  ]) {
    test('inchangé : $texte', () async {
      expect((await Ecluse.redact(texte)).maskedText, texte);
    });
  }

  // La sonde de #2134 : la lecture ne prend rien à celle de « c/ ».
  for (final (texte, noms) in const [
    (
      'Divorce de Vve Zorvanec Quilmarrec c/ Brenholec',
      ['Zorvanec', 'Quilmarrec', 'Brenholec']
    ),
    (
      'succession de la Zorvanec Quilmarrec Brenholec c/ Kervadoc',
      ['Zorvanec', 'Quilmarrec', 'Brenholec', 'Kervadoc']
    ),
    (
      'divorce Zorvanec Quilmarrec Brenholec c/ Kervadoc',
      ['Zorvanec', 'Quilmarrec', 'Brenholec', 'Kervadoc']
    ),
  ]) {
    test('rien ne repart en clair : $texte', () async {
      final masque = (await Ecluse.redact(texte)).maskedText;
      for (final nom in noms) {
        expect(masque, isNot(contains(nom)));
      }
    });
  }

  // P2-1596 : libellés, rôles, tableaux et « chiffre d’affaire » de la sonde
  // de #2188.
  for (final texte in const [
    'Affaire Montant',
    'Succession Notaire',
    'Affaire Héritier',
    'Affaire\tMontant\tStatut',
    'Affaire\tZorvanec',
    'Succession Zorvanec\tStatut',
    'Le chiffre\td\u2019affaire Consolidé.',
    'Le chiffre  d\u2019affaire Consolidé.',
    'Le chiffre d\u00A0affaire Consolidé.',
    'Le chiffre d\u2019\u00A0affaire Consolidé.',
    'Les chiffres d\u2019affaire Consolidé.',
  ]) {
    test('inchangé : ${texte.replaceAll('\t', '⇥')}', () async {
      expect((await Ecluse.redact(texte)).maskedText, texte);
    });
  }

  // Sonde de #2251 : le libellé d'un formulaire reste lisible devant sa donnée.
  for (final texte in const [
    'Affaire Nir 184073961204559',
    'Affaire Rpps 10004382171',
    'Affaire Iban FR3230004000310000123456743',
    'Affaire Siret 73210485600016',
    'Affaire Tel 06 39 98 41 27',
    'Affaire Portable 06 39 98 41 27',
    'Affaire Fax 06 39 98 41 27',
    'Affaire Mail paul.morel@example.org',
    'Affaire Domicile 12 rue Haute, 25000 Besançon',
    'Affaire Date de naissance : 04/05/1998',
    'Affaire Mot de passe : Xk9!mzPq',
  ]) {
    test('libellé intact : $texte', () async {
      final libelle = texte.split(' ')[1];
      expect((await Ecluse.redact(texte)).maskedText,
          startsWith('Affaire $libelle '));
    });
  }

  // Le libellé reste lisible, le nom qui le suit reste masqué.
  for (final libelle in const [
    'Nom', 'Héritier', 'Notaire', 'Avocat', 'Juge', 'Tuteur', 'Partie', //
    'Témoin',
  ]) {
    test('nom derrière le libellé $libelle', () async {
      final r = await Ecluse.redact('Affaire $libelle Zorvanec.');
      expect(r.maskedText, 'Affaire $libelle [NOM_1].');
    });
  }

  test('aucune épithète ni rubrique de dossier n’est un nom de l’Insee', () {
    final connus = <String>{};
    for (final fichier in const [
      'patronymes_effectifs.tsv.gz',
      'first_names_effectifs.tsv.gz',
      'first_names.txt.gz',
    ]) {
      final f = File('../ecluse_reference/assets/$fichier');
      for (final l in const LineSplitter()
          .convert(utf8.decode(gzip.decode(f.readAsBytesSync())))) {
        final n = normName(l.split('\t').first).toLowerCase();
        connus
          ..add(n)
          ..addAll(n.split(RegExp(r"[ \-']")));
      }
    }
    expect(connus.length, greaterThan(200000));
    expect(
        {...NameDetector.epithetesDeDossier, ...NameDetector.nomsDeDossier}
            .where(connus.contains),
        isEmpty);
  });
}
