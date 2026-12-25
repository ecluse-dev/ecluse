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
    'rang réduit à un nom, seul': 'Nom;Poste\nQuorvaux',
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
}
