import 'dart:convert';
import 'dart:io';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_redact/src/heuristics/metier_patronyme_detector.dart';
import 'package:test/test.dart';

/// Correctif de P2-920 (sonde de #1449) : ce qui était masqué derrière un
/// métier avant P2-920 et ne l'était plus, alors que ce peut être un nom.
void main() {
  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte,
        reason: 'restauration inexacte');
    return r.maskedText;
  }

  // Phrase reçue → ce que le mot ou la particule ne doit plus laisser lire.
  const cas = {
    'L\'infirmière Ascension passe.': 'Ascension',
    'Infirmière ASCENSION, poste 12': 'ASCENSION',
    'Le médecin D\'Ascension passe.': 'Ascension',
    'L\'aide-soignante Had est absente.': 'Had',
    'Le médecin Né le 3 passera.': 'Né',
    'L\'infirmière Tél 12 lits au compteur.': 'Tél',
    'Médecin Van Tél : 06 39 98 12 34': 'Van',
    'L\'infirmière De La Paix passe.': 'De La',
    'L\'infirmière Des Travaux passe.': 'Des',
    'L\'infirmière Du Site passe.': 'Du Site',
    'L\'infirmière Le Personnel passe.': 'Le Personnel',
    'L\'infirmière De La Direction passe.': 'De La',
    'L\'infirmière De La Recherche passe.': 'De La',
    'L\'infirmière Des Services passe.': 'Des',
  };
  for (final MapEntry(:key, :value) in cas.entries) {
    test('masqué : $key', () async {
      expect(await masque(key), isNot(contains(value)));
    });
  }

  test('aucun mot écarté, hors sigle, n’est un prénom du fichier', () {
    String cle(String mot) {
      const avec = 'àâäéèêëîïôöùûüÿç';
      const sans = 'aaaeeeeiioouuuyc';
      return mot
          .toLowerCase()
          .split('')
          .map((c) => avec.contains(c) ? sans[avec.indexOf(c)] : c)
          .join();
    }

    final separateur = RegExp('[ \'-]');
    final prenoms = <String>{};
    final fichier =
        File('../ecluse_reference/assets/first_names_effectifs.tsv.gz');
    for (final ligne in const LineSplitter()
        .convert(utf8.decode(gzip.decode(fichier.readAsBytesSync())))) {
      if (ligne.startsWith('#')) continue;
      final nom = cle(ligne.split('\t').first);
      prenoms
        ..add(nom)
        ..addAll(nom.split(separateur));
    }
    final fautifs = [
      for (final mot in MetierPatronymeDetector.motsNonPatronymes)
        if (prenoms.contains(mot)) mot,
    ];
    expect(fautifs.length, 0, reason: 'mots écartés qui sont des prénoms');
  });
}
