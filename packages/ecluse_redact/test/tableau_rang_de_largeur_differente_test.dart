import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1158 : un premier rang plus large ou plus étroit que son en-tête faisait
/// ignorer le tableau sans rien dire, noms en clair (`LIMITES.md` § 5.2.10
/// promet un refus). Noms inventés.
void main() {
  const refus = {
    'rang trop large': 'Nom;Poste\nQuorvaux;Tuteur;Drouvier',
    'rang trop large, tabulation': 'Nom\tPoste\nQuorvaux\tTuteur\tDrouvier',
    'rang trop large, barre': 'Nom|Poste\nQuorvaux|Tuteur|Drouvier',
    'rang trop large, virgule': 'Nom,Prénom,Ville\nQuorvaux,Anne,Dole,12',
    'rang trop court': 'Nom;Prénom;Service\nQuorvaux;Anne\nBrelard;Jean;AS',
    'rang trop large suivi de rangs justes':
        'Nom;Poste\nQuorvaux;Tuteur;Drouvier\nBrelard;IDE',
    'colonne de personnes': 'Patient;Chambre\nQuorvaux;12;nuit',
    'guillemet non fermé au premier rang': 'Nom;Poste\n"Quorvaux;IDE',
    'rang réduit à un nom, puis un rang juste':
        'Nom;Poste\nQuorvaux\nBrelard;IDE',
    'rang réduit à un nom au milieu du tableau':
        'Nom;Poste\nBrelard;IDE\nQuorvaux\nDrouvier;AS',
    'deux noms restés seuls de suite':
        'Nom;Poste\nBrelard;IDE\nQuorvaux\nZavrillec\nDrouvier;AS',
    'nom resté seul avec sa civilité': 'Nom;Poste\nM. Quorvaux\nBrelard;IDE',
    'virgules suivies d’une espace':
        'Nom, Prénom, Ville\nQuorvaux, Anne, Dole, 12',
    'commentaire long en trop':
        'Nom;Poste\nQuorvaux;IDE;très bonne intégration dans toute l’équipe de nuit',
    'commentaire long en trop, virgule':
        'Nom,Poste\nQuorvaux,IDE,très bonne intégration dans toute l’équipe de nuit',
    'virgule dans le commentaire':
        'Nom,Poste\nQuorvaux,IDE,calme, mais fatigué',
    'en-tête au libellé long':
        'Nom;Date de la dernière visite\nQuorvaux;12;nuit',
  };
  for (final MapEntry(key: cas, value: texte) in refus.entries) {
    test('refus explicite : $cas', () async {
      await expectLater(
        Ecluse.redact(texte),
        throwsA(isA<TableauAmbiguException>()
            .having((e) => e.ligne, 'ligne', greaterThan(1))
            .having(
                (e) => e.toString(), 'message', isNot(contains('Quorvaux')))),
      );
    });
  }

  const acceptes = {
    'phrase qui commence par « Nom, prénom »':
        'Nom, prénom et adresse seront demandés\nMerci, à bientôt, et bonne nuit',
    'titre suivi de la vraie ligne d’en-tête':
        'Nom, Prénom\nNom,Prénom,Ville\nQuorvaux,Anne,Dole',
    'phrase sous l’en-tête':
        'Nom;Poste\nLa liste sera envoyée demain matin à toute l’équipe de nuit.',
    'ligne vide après l’en-tête': 'Nom;Poste\n\nMerci;à;tous',
    'libellé seul sous l’en-tête': 'Nom;Poste\nStatut',
    'texte après le tableau':
        'Nom;Poste\nQuorvaux;IDE\nTransmissions du soir\nRien à signaler.',
    'courriel sous l’en-tête':
        'Nom,Poste\nBonjour, je vous envoie la liste, merci',
    'saisie « libellé : valeur » après une tabulation':
        'Nom\t: Ornans BLANC Ousmane Cordialement,\nMarie Vuillemot',
    'saisie « Nom : » puis une adresse coupée':
        'Nom :\tM. Pierre Quorvaux 27\nchemin\nde la Fontaine, 58822 Saint-Claude.',
    'longue phrase à point-virgule':
        'Nom;Poste\nMerci de me renvoyer la liste complète avant vendredi ; '
            'je la transmets ensuite ; bonne journée',
  };
  for (final MapEntry(key: cas, value: texte) in acceptes.entries) {
    test('pas de refus : $cas', () async {
      await expectLater(Ecluse.redact(texte), completes);
    });
  }

  // P2-1179 : une ligne ordinaire sous un tableau le finit, sans refus.
  const ordinaires = [
    'Merci', 'Cordialement', 'Mardi', '---', '-----', 'RAS', 'Bonne journée', //
    'Rien à signaler', 'Voir ci-joint', 'EHPAD', 'Accueil de jour', //
    'Adresse inconnue', 'Chambre douze', 'Semaine prochaine', 'IDE',
  ];
  for (final ligne in ordinaires) {
    for (final sep in [';', '\t', '|', ',']) {
      test('ligne ordinaire « $ligne » (séparateur ${sep.codeUnitAt(0)})',
          () async {
        final entete = 'Nom${sep}Poste';
        final seule = await Ecluse.redact('$entete\n$ligne');
        expect(seule.maskedText, endsWith('\n$ligne'));
        final apres = await Ecluse.redact('$entete\nQuorvaux${sep}IDE\n$ligne');
        expect(apres.maskedText, endsWith('\n$ligne'));
        expect(apres.maskedText, isNot(contains('Quorvaux')));
      });
    }
  }

  const finsDeTableau = {
    'signature après le tableau':
        'Nom;Poste\nQuorvaux;IDE\nCordialement\nCadre de santé ; EHPAD',
    'second tableau après un mot':
        'Nom;Poste\nQuorvaux;IDE\nMerci\nHeure;Tâche\n8h;toilette',
    'courriel sous un en-tête à virgules suivies d’une espace':
        'Nom, Prénom, Adresse\nBonjour, je reviens vers vous',
  };
  for (final MapEntry(key: cas, value: texte) in finsDeTableau.entries) {
    test('pas de refus : $cas', () async {
      await expectLater(Ecluse.redact(texte), completes);
    });
  }

  const nomsSeuls = {
    'seul sous l’en-tête': 'Nom;Poste\nQuorvaux',
    'seul, puis une ligne vide': 'Nom;Poste\nQuorvaux\n\nMerci',
    'dernier rang tronqué': 'Nom;Poste\nBrelard;IDE\nQuorvaux',
    'dernier rang tronqué, tabulation': 'Nom\tPoste\nBrelard\tIDE\nQuorvaux',
    'dernier rang tronqué, barre': 'Nom|Poste\nBrelard|IDE\nQuorvaux',
  };
  for (final MapEntry(key: cas, value: texte) in nomsSeuls.entries) {
    test('nom resté seul masqué : $cas', () async {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, isNot(contains('Quorvaux')));
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  }

  // P2-1179 : sur la vue recollée, deux rangs sains paraissaient un rang trop
  // large ; la première lecture était abandonnée et l'identifiant coupé
  // repartait en clair.
  test('identifiant coupé sur deux lignes sous un tableau : masqué', () async {
    const texte = 'Chambre;Patient;Naissance\n12;Quorvaux;07/08/1937\n'
        '14;Brelard;02/03/1941\n\n'
        'Merci, voici le tél 06 39\n98 41 72, à rappeler.';
    final r = await Ecluse.redact(texte);
    expect(r.maskedText, isNot(contains('98 41 72')));
    expect(r.maskedText, isNot(contains('Quorvaux')));
  });

  // P2-1216 : un rang tronqué à complément laissait en clair les rangs suivants.
  for (final rang in [
    'J. Quorvaux', 'Quorvaux J.', 'Quorvaux (nuit)', 'Quorvaux 12', //
    '- Quorvaux', 'quorvaux anne', 'de Quorvaux', 'Quorvaux :',
  ]) {
    for (final sep in [';', '\t', '|', ',']) {
      test('refus : rang tronqué « $rang » (${sep.codeUnitAt(0)})', () async {
        for (final avant in ['', 'Brelard${sep}IDE\n']) {
          final texte = 'Nom${sep}Poste\n$avant$rang\n'
              'Drouvier${sep}AS\nZavrillec${sep}ASH';
          await expectLater(
              Ecluse.redact(texte), throwsA(isA<TableauAmbiguException>()));
        }
      });
    }
  }

  const etiquettes = [
    'Sexe féminin', 'Ville Dole', 'Commune Vesoul', 'Motif chute', //
    'Contact famille', 'Mobilité réduite', 'Objet transfert',
    'Sortie autorisée',
  ];
  for (final ligne in etiquettes) {
    test('étiquette seule lisible : $ligne', () async {
      for (final avant in ['', 'Brelard;IDE\n']) {
        final r = await Ecluse.redact('Nom;Poste\n$avant$ligne');
        expect(r.maskedText, endsWith('\n$ligne'));
      }
    });
  }

  for (final sep in [';', '\t', '|', ',']) {
    test('séparateur final en trop : lu, pas refusé (${sep.codeUnitAt(0)})',
        () async {
      final texte = 'Nom${sep}Poste\nQuorvaux${sep}IDE$sep\n'
          'Drouvier${sep}AS$sep$sep';
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, isNot(contains('Quorvaux')));
      expect(r.maskedText, isNot(contains('Drouvier')));
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  }

  // La cellule du nom resté seul prenait la place de la lecture des détecteurs
  // de noms, et le dossier n'apprenait plus le patronyme.
  for (final piece in [
    'Nom;Poste\nPaul Malvaux',
    'Nom\tNote\nAllard\t24\nPaul Malvaux',
    'Nom;Poste\nMalvaux Anne-Marie',
    'Nom;Poste\nBrelard;IDE\nM. Malvaux',
  ]) {
    test('le dossier apprend le nom resté seul : $piece', () async {
      final dossier = Dossier();
      await Ecluse.redact(piece, dossier: dossier);
      final r = await Ecluse.redact('Vu Malvaux ce matin.', dossier: dossier);
      expect(r.maskedText, isNot(contains('Malvaux')));
    });
  }

  test('le dossier n’apprend pas « Gants » seul sur sa ligne', () async {
    final dossier = Dossier();
    await Ecluse.redact('Nom;Poste\nGants', dossier: dossier);
    final r = await Ecluse.redact('Commander des gants.', dossier: dossier);
    expect(r.maskedText, 'Commander des gants.');
  });

  for (final titre in [
    'Version 3', 'Groupe 2', 'Aile B.', 'Bloc 4', '2 personnes', //
    'Planning 2026', 'Signature :',
  ]) {
    test('pas de refus : intertitre « $titre » entre deux tableaux', () async {
      await expectLater(
          Ecluse.redact('Nom;Poste\nBrelard;IDE\n$titre\nLever;8h'), completes);
    });
  }
}
