import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1749 : en « ; » et « , », une ligne vide au milieu d'une liste ne fait
/// plus perdre les colonnes de noms et de matricules. Données inventées,
/// graine 1749.
void main() {
  const syl = ['ba', 'ro', 'mi', 'quel', 'vor', 'tan', 'du', 'lin', 'pra'];
  const prenoms = ['Julie', 'Hugo', 'Emma', 'Louis', 'Claire', 'Paul'];
  const entetes = ['Nom', 'Prénom', 'Matricule', 'Téléphone', 'Adresse'];

  for (final sep in const [';', ',']) {
    for (final vides in const [false, true]) {
      test('séparateur « $sep »${vides ? ', cases vides' : ''}', () async {
        var noms = 0;
        var matricules = 0;
        for (var i = 0; i < 10; i++) {
          final r = Random(1749 + i);
          String mot() {
            final m = List.generate(2 + r.nextInt(2), (_) => syl[r.nextInt(9)])
                .join();
            return m[0].toUpperCase() + m.substring(1);
          }

          final rangees = [
            for (var l = 0; l < 20; l++)
              [
                mot(),
                prenoms[r.nextInt(prenoms.length)],
                'BK${10000 + r.nextInt(89999)}',
                '06 39 98 ${10 + r.nextInt(89)} ${10 + r.nextInt(89)}',
                '${1 + r.nextInt(89)} rue des Lilas 25000 Besançon',
              ]
          ];
          if (vides) {
            for (final c in rangees) {
              for (var k = 2; k < 5; k++) {
                if (r.nextInt(4) == 0) c[k] = '';
              }
            }
          }
          final texte = [
            entetes.join(sep),
            for (final c in rangees.take(10)) c.join(sep),
            '',
            for (final c in rangees.skip(10)) c.join(sep),
          ].join('\n');
          final masque = (await Ecluse.redact(texte)).maskedText;
          noms += rangees.where((c) => masque.contains(c[0])).length;
          matricules += rangees
              .where((c) => c[2].isNotEmpty && masque.contains(c[2]))
              .length;
        }
        expect((noms, matricules), (0, 0));
      });
    }
  }

  const liste = 'Nom;Prénom;Matricule\nZorvor;Julie;BK12345\n';

  test('second tableau à en-tête : pas masqué, pas de refus', () async {
    for (final second in const [
      'Référence;Désignation;Quantité\nREF-1;Fauteuil;4',
      'Lot;Article;Stock\nL12;Matelas;8',
      'Salle;Service;Étage\nBleue;Accueil;Deux',
      'Objet;Quai\nDrap;Nord',
      'Merci de votre retour.',
      'Pour information, la réunion est reportée.',
      'Cordialement;;;;\nLe service;des entrées',
    ]) {
      final t = '$liste\n$second\n';
      final masque = (await Ecluse.redact(t)).maskedText;
      expect(masque.substring(masque.indexOf('\n\n')), '\n\n$second\n',
          reason: second);
    }
  });

  test('liste sans chiffre : la suite est masquée', () async {
    final masque =
        (await Ecluse.redact('Nom;Prénom\nZorvor;Julie\n\n\nQuelda;Hugo\n'))
            .maskedText;
    expect(masque, isNot(contains('Quelda')));
  });

  test('coût linéaire : 3000 lignes vides alternées', () async {
    final t = liste + '\nQuelda;Hugo;BK23456\n' * 3000;
    final sw = Stopwatch()..start();
    final masque = (await Ecluse.redact(t)).maskedText;
    expect(masque, isNot(contains('Quelda')));
    expect(sw.elapsed, lessThan(const Duration(seconds: 30)));
  });

  test('dates entre guillemets après la ligne vide (mesure P2-1740)', () async {
    for (final sep in const [';', ',']) {
      final r = ['"Nom"', '"Date de naissance"'].join(sep);
      final t = '$r\n"Zorvor"$sep"12/03/1950"\n\n'
          '"Quelda"$sep"23/11/1937"\n"Minvo"$sep"08/01/1941"\n';
      final masque = (await Ecluse.redact(t)).maskedText;
      for (final v in const ['Quelda', 'Minvo', '23/11/1937', '08/01/1941']) {
        expect(masque, isNot(contains(v)), reason: '$sep $v');
      }
    }
  });

  // Sonde de #2470 : citée, une case sans date qui commence par « date » était
  // prise pour un en-tête, et les dates suivantes repartaient en clair.
  test('case citée « date … » après la ligne vide : la suite reste lue',
      () async {
    for (final sep in const [';', ',', '\t']) {
      for (final mention in const [
        'date ?',
        'Date erronée',
        'date illisible sur la copie',
        'Date de naissance inconnue',
        'date non communiquée par la famille',
      ]) {
        String l(List<String> c) => c.join(sep);
        final tete = l(['Nom', 'Date de naissance', 'Matricule']);
        final zorvor = l(['Zorvor', '12/03/1950', 'BK1']);
        final suite = [
          l(['Vormidan', '"$mention"', 'BK2']),
          l(['Talnedon', '07/08/1939', 'BK3']),
        ].join('\n');
        for (final t in [
          '$tete\n$zorvor\n\n$suite\n',
          '$tete\n\n$suite\n',
        ]) {
          final masque = (await Ecluse.redact(t)).maskedText;
          expect(masque, isNot(contains('07/08/1939')),
              reason: '$sep $mention');
        }
      }
    }
  });

  // Sonde de #2470 : la reprise avalait l'en-tête du tableau suivant.
  for (final texte in [
    'Matricule;Chambre;Poste\n40317;101;AS\n\nLot 2;Créneau;Matricule\nMatin;Nuit;58261',
    'Matricule;Chambre;Nom\n40317;101;Zorvor\n\nLot 2;Matricule;Poste\nMatin;58261;Nuit',
    'Matricule;Nom;Poste\n40317;Zorvor;AS\n\nLundi 5;Mardi 6;Matricule\nBravo;Charlie;58261',
    'Matricule;Nom;Poste\n40317;Zorvor;AS\n\nVague;;IPP\nBravo;Charlie;58261',
    'Matricule;Chambre;Poste\n40317;101;AS\n\nAnnexe 2;;\nLot 2;Créneau;Matricule\nMatin;Nuit;58261',
  ]) {
    test('en-tête suivant relu : ${texte.split('\n').reversed.elementAt(1)}',
        () async {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, isNot(contains('58261')));
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  }

  // La cellule reprise réservait son texte : le dossier n'apprenait plus un
  // patronyme qu'il masquait dans les pièces suivantes sans la reprise.
  for (final (nom, texte) in [
    (
      'Allard',
      'Nom;Nom Prénom;Matricule\nZorvor Emma;BALZUC, Jean.;830707\n\n'
          'Balzuc Rose;ALLARD Rose;588743\n'
          'Quelda (Zorvor);Talnedon Julie;225897',
    ),
    (
      'Vasseur',
      'Prénom;Nom\nEmma;ALLARD Jean\nJulie;CARRÉ Rose\n\n'
          'Paul;Balzuc, Emma Vasseur.\nRose;QUELDA Rose',
    ),
  ]) {
    test('dossier : « $nom » reste appris après une ligne vide', () async {
      final d = Dossier();
      addTearDown(d.fermer);
      await Ecluse.redact(texte, dossier: d);
      final suite = await Ecluse.redact('Voir $nom.', dossier: d);
      expect(suite.maskedText, isNot(contains(nom)));
    });
  }

  // Pilote, tête aad5ca7 : la suite lue n'est jamais apprise par le dossier, et
  // s'arrête à une ligne qui n'est pas une rangée.
  const avant = 'Nom;Prénom;Matricule\nVaudrin;Julie;4821\n'
      'Oustry;Karim;4822\n\n';

  test('dossier : rien de ce qui suit la ligne vide n\'est appris', () async {
    final d = Dossier();
    addTearDown(d.fermer);
    await Ecluse.redact(
        'Nom;Matricule\nVaudrin;A48213\nOustry;A48214\n\nQuorvaux;A48215\n',
        dossier: d);
    final suite =
        await Ecluse.redact('Revoir Quorvaux. Revoir Vaudrin.', dossier: d);
    expect(suite.maskedText, contains('Quorvaux'));
    expect(suite.maskedText, isNot(contains('Vaudrin')));
  });

  test('dossier : « Gants » et « matériel » restent lisibles ensuite',
      () async {
    final d = Dossier();
    addTearDown(d.fermer);
    await Ecluse.redact(
        'Nom;Matricule\nVaudrin;A48213\nOustry;A48214\n\nMatériel;\nGants;200',
        dossier: d);
    const phrase = 'Les gants du matériel sont arrivés.';
    expect((await Ecluse.redact(phrase, dossier: d)).maskedText, phrase);
  });

  for (final ligne in [
    ';Lundi;Mardi',
    'Total;;30',
    'CP;25000;',
    'Poids;72 kg;',
    'Taille;165 cm;',
    'Chambre;214;',
    'Gants;200;3',
  ]) {
    test('la suite s\'arrête : $ligne', () async {
      final texte = '$avant$ligne\n';
      final masque = (await Ecluse.redact(texte)).maskedText;
      expect(masque, endsWith('\n\n$ligne\n'), reason: masque);
    });
  }
}
