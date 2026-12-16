import 'dart:convert';
import 'dart:io';

import 'package:ecluse_redact/ecluse_redact.dart';
// ignore: avoid_relative_lib_imports
import 'package:ecluse_redact/src/heuristics/noms_communs_sujet.dart';
import 'package:test/test.dart';

/// Noms communs, sigles et étiquettes de formulaire en début de phrase devant
/// « a » + participe (P2-618, décision 134). La règle de P2-613 masquait
/// « Courrier a été envoyé » (sonde de #1016 : 75 % des mots d'usage, 73 % des
/// étiquettes, 50 % des établissements en nom commun, 45 % des sigles).
///
/// Chemin mesuré : `Ecluse.redact(texte)` sans option. Tous les mots sont des
/// mots de la langue ; les noms de personne sont inventés (aucune donnée réelle).
void main() {
  const familles = <String, List<String>>{
    'rôles': ['Stagiaire', 'Brancardier'],
    'mots d\'usage': [
      'Traitement', 'Examen',
      'Transfert', 'Repas', 'Accord', 'Sortie', 'Visite', 'Réunion', //
      'Plainte', 'Contrat', 'Celui-ci',
    ],
    'établissements en nom commun': [
      'Pharmacie',
      'Préfecture',
      'Institut',
      'Maternité',
    ],
    'sigles': [
      'SAMU',
      'CNIL',
      'Cpam',
      'Mdph',
      'Caf',
      'Samu',
      'Urssaf',
    ],
    'étiquettes de formulaire': [
      'Adresse',
      'Téléphone',
      'Nom',
      'Contact',
      'Statut',
      'Motif',
      'Objet',
      'Observation',
      'Commentaire',
    ],
    'début de phrase en milieu de texte': ['Quelqu’un'],
  };
  const phrases = [
    '%s a été envoyé.',
    '%s a validé le dossier.',
    '%s a demandé un rendez-vous.',
  ];

  for (final MapEntry(key: famille, value: mots) in familles.entries) {
    for (final mot in mots) {
      test('en clair ($famille) : $mot', () async {
        for (final modele in phrases) {
          for (final texte in [
            modele.replaceFirst('%s', mot),
            'Un colis est arrivé. ${modele.replaceFirst('%s', mot)}',
          ]) {
            final r = await Ecluse.redact(texte);
            expect(r.maskedText, texte, reason: r.maskedText);
          }
        }
      });
    }
  }

  // Principe 0 : les noms qui étaient masqués restent masqués.
  const masques = <String, String>{
    'Un colis est arrivé. Quenelle a demandé un rendez-vous.': 'Quenelle',
    'Un colis est arrivé. Garmondin a été hospitalisé jeudi.': 'Garmondin',
    'Un colis est arrivé. Brisemotte a dit non.': 'Brisemotte',
    'Quenelle a confirmé le rendez-vous.': 'Quenelle',
    // Patronymes qui sont aussi des noms communs : le sur-masquage prime.
    'Un colis est arrivé. Boulanger a demandé un rendez-vous.': 'Boulanger',
    'Un colis est arrivé. Marchand a refusé le transfert.': 'Marchand',
    'Un colis est arrivé. Voisin a été hospitalisé jeudi.': 'Voisin',
    'Un colis est arrivé. Parent a appelé hier.': 'Parent',
    // Décision du mainteneur (15 décembre) : un mot qui existe comme nom de
    // famille au fichier INSEE reste masqué, quel que soit son effectif.
    'Un colis est arrivé. Courrier a été envoyé.': 'Courrier',
    'Un colis est arrivé. Bilan a été validé.': 'Bilan',
    'Un colis est arrivé. Mairie a été prévenue.': 'Mairie',
    'Un colis est arrivé. Équipe a demandé un rendez-vous.': 'Équipe',
    'Un colis est arrivé. Mail a été envoyé.': 'Mail',
    'Un colis est arrivé. Prénom a été noté.': 'Prénom',
    'Un colis est arrivé. Bébé a été hospitalisé.': 'Bébé',
    'Un colis est arrivé. Rien a été décidé.': 'Rien',
    'Un colis est arrivé. Ars a validé le dossier.': 'Ars',
    // Une civilité ou un prénom devant garde la main sur la liste.
    'Mme Courrier a demandé un rendez-vous.': 'Courrier',
    'Un colis est arrivé. Le Dr Haddad, Quenelle a refusé le rendez-vous.':
        'Quenelle',
  };
  for (final MapEntry(key: texte, value: reste) in masques.entries) {
    test('masqué : $texte', () async {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, isNot(contains(reste)), reason: r.maskedText);
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  }

  test('« Courrier a confirmé » garde le comportement de P2-220', () async {
    final r = await Ecluse.redact('Un colis est arrivé. Courrier a confirmé.');
    expect(r.maskedText, isNot(contains('Courrier')), reason: r.maskedText);
  });

  test('un nom commun après une particule reste masqué (sur-masquage)',
      () async {
    final r = await Ecluse.redact('La fille de Courrier a été prévenue.');
    expect(r.maskedText, isNot(contains('Courrier')), reason: r.maskedText);
  });

  test('le nom masqué plus loin reste masqué (patronyme établi)', () async {
    final r = await Ecluse.redact(
      'Mme Courrier a appelé. Courrier a été rappelée.',
    );
    expect(r.maskedText, isNot(contains('Courrier')), reason: r.maskedText);
  });

  // Critère INSEE (principe 0 strict, décision du 15 décembre) : aucun mot de
  // la liste n'existe comme nom de famille au fichier INSEE des noms du dépôt,
  // quel que soit son effectif, ni comme prénom d'au moins 20 naissances.
  test('aucun mot de la liste n\'est un patronyme INSEE ni un prénom >= 20',
      () {
    String plie(String s) => s
        .toLowerCase()
        .replaceAll(RegExp('[àâä]'), 'a')
        .replaceAll(RegExp('[éèêë]'), 'e')
        .replaceAll(RegExp('[îï]'), 'i')
        .replaceAll(RegExp('[ôö]'), 'o')
        .replaceAll(RegExp('[ùûü]'), 'u')
        .replaceAll('ç', 'c')
        .replaceAll('-', ' ')
        .replaceAll("'", '')
        .replaceAll('’', '');
    final interdits = <String>{};
    const sources = <String, int>{
      'patronymes_effectifs.tsv.gz': 0,
      'first_names_effectifs.tsv.gz': 20,
    };
    for (final MapEntry(key: f, value: seuil) in sources.entries) {
      final octets = File('../ecluse_reference/assets/$f').readAsBytesSync();
      final lignes = const LineSplitter().convert(
        utf8.decode(gzip.decode(octets)),
      );
      expect(lignes.where((l) => !l.startsWith('#')).length, greaterThan(1000));
      for (final l in lignes) {
        if (l.isEmpty || l.startsWith('#')) continue;
        final c = l.split('\t');
        if ((int.tryParse(c[1]) ?? 0) >= seuil) interdits.add(plie(c[0]));
      }
    }
    final fautifs = [
      for (final mot in nomsCommunsSujet)
        if (interdits.contains(plie(mot))) mot,
    ];
    expect(fautifs, isEmpty);
  });
}
