import 'dart:convert';
import 'dart:io';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_redact/src/heuristics/metier_patronyme_detector.dart';
import 'package:test/test.dart';

/// Derrière un métier (P2-920) : un mot de spécialité, de grade, de matériel ou
/// une étiquette n'est pas un nom, et une particule n'est pas un nom à elle
/// seule. Cas du rapport de sonde de #1428. Noms inventés, numéros fictifs.
void main() {
  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte,
        reason: 'restauration inexacte');
    return r.maskedText;
  }

  const lisibles = [
    'Le juge Aux affaires familiales statue.',
    'Le médecin Avant de partir.',
    'Appeler le médecin Après le repas.',
    'Le médecin Gériatre passe.',
    'Le médecin Urgentiste passe.',
    'La secrétaire Comptable passe.',
    'La secrétaire Cheffe passe.',
    'Le moniteur Multiparamétrique sonne.',
    'Le moniteur Cardiaque sonne.',
    'La secrétaire Aujourd’hui au plus tard.',
    'Infirmière UHCD ce soir.',
    'La directrice ADAPEI.',
    'Directeur Des Soins.',
    'Directrice De La Qualité.',
    'Juge Des Tutelles.',
    'Avocat Au Barreau.',
  ];
  for (final phrase in lisibles) {
    test('lisible : $phrase', () async {
      expect(await masque(phrase), phrase);
    });
  }

  const etiquettes = {
    'Médecin Tél : 06 39 98 12 34': 'Médecin Tél : [TELEPHONE_1]',
    'Médecin Tél. 06 39 98 12 34': 'Médecin Tél. [TELEPHONE_1]',
    'Directeur Né le 12/03/1950': 'Directeur Né le [DATE_NAISSANCE_1]',
    'Médecin Fax : 06 39 98 12 34': 'Médecin Fax : [TELEPHONE_1]',
    'Médecin Portable 06 39 98 12 34': 'Médecin Portable [TELEPHONE_1]',
  };
  for (final MapEntry(:key, :value) in etiquettes.entries) {
    test('étiquette : $key', () async => expect(await masque(key), value));
  }

  // La particule ne suffit pas : tout le nom part, ou rien.
  const particules = [
    'Des Quorvaux',
    'Da Quorvaux',
    'El Quorvani',
    'Ben Quorvani',
    'Van der Quorve',
    'De La Quorve',
    'Da Silva',
    'El Amrani',
    'Van der Meulen',
    'EL AMRANI',
    'DA SILVA',
    'DES QUORVAUX',
    'LE QUORVAUX',
  ];
  for (final nom in particules) {
    test('en entier : $nom', () async {
      expect(await masque('L’infirmière $nom passe.'),
          'L’infirmière [NOM_1] passe.');
    });
  }

  // Un patronyme reste un nom, même quand c'est aussi un mot d'usage, et une
  // étiquette sans sa donnée aussi.
  const masques = [
    'Le médecin Merci a signé.',
    'Le médecin Barreau a signé.',
    'Juge De Paix.',
    'Le médecin Tel : 06 39 98 12 34',
    'Le médecin Tél a signé.',
    'Le médecin Né rappelle.',
  ];
  for (final phrase in masques) {
    test('masqué : $phrase', () async {
      expect(await masque(phrase), contains('[NOM_1]'));
    });
  }

  test('aucun mot écarté n’est un patronyme du fichier du dépôt', () {
    String cle(String mot) {
      const avec = 'àâäéèêëîïôöùûüÿç';
      const sans = 'aaaeeeeiioouuuyc';
      return mot
          .toLowerCase()
          .replaceAll('œ', 'oe')
          .replaceAll('æ', 'ae')
          .split('')
          .map((c) => avec.contains(c) ? sans[avec.indexOf(c)] : c)
          .join();
    }

    final separateur = RegExp('[ \'’-]');
    final patronymes = <String>{};
    final fichier =
        File('../ecluse_reference/assets/patronymes_effectifs.tsv.gz');
    for (final ligne in const LineSplitter()
        .convert(utf8.decode(gzip.decode(fichier.readAsBytesSync())))) {
      if (ligne.startsWith('#')) continue;
      final nom = cle(ligne.split('\t').first);
      // Un nom composé écrit avec une espace livre chacun de ses morceaux.
      patronymes
        ..add(nom)
        ..addAll(nom.split(separateur));
    }
    final fautifs = [
      for (final mot in MetierPatronymeDetector.motsNonPatronymes)
        if (patronymes.contains(mot)) mot,
    ];
    expect(fautifs.length, 0, reason: 'mots écartés qui sont des patronymes');
  });
}
