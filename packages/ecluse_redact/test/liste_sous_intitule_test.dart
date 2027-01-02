// P2-1820 : une liste sous « Résidents », « Présents », « Absents » ou
// « Participants » est lue comme des noms (spec P2-1813, variante E).
// Noms inventés.
import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:ecluse_redact/src/heuristics/liste_sous_intitule_detector.dart';
import 'package:test/test.dart';

Future<String> masque(String texte, {Dossier? dossier}) async {
  final r = await Ecluse.redact(texte, dossier: dossier);
  if (dossier == null) {
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
  }
  return r.maskedText;
}

void aucunNomEnClair(String sortie, List<String> noms) {
  for (final nom in noms) {
    expect(sortie, isNot(contains(nom)), reason: sortie);
  }
}

/// Témoins écrits par un agent qui n'avait pas vu la règle (spec P2-1813) :
/// 150 mots qu'on trouve sous ces intitulés et qui ne sont pas des personnes.
final List<String> independants =
    ('Néant Aucun Aucune Personne Idem Complet Incomplet Absent Présent '
            'Excusé Excusée Excusés Retard Congés Congé Maladie Formation '
            'Récupération Repos Vacances Férié Astreinte Garde Veille Nuit Matin '
            'Matinée Midi Soir Soirée Journée Après-midi Week-end Lundi Mardi '
            'Mercredi Jeudi Vendredi Samedi Dimanche Semaine Aujourd’hui Demain '
            'Hier Educateur Éducatrice Moniteur Monitrice Infirmier Infirmière '
            'Aide-soignant Aide-soignante Psychologue Psychiatre Ergothérapeute '
            'Kinésithérapeute Orthophoniste Psychomotricien Animateur Animatrice '
            'Directeur Directrice Cadre Secrétaire Stagiaire Apprenti Remplaçant '
            'Remplaçante Intérimaire Bénévole Veilleur Veilleuse Cuisinier '
            'Lingère Chauffeur Médecin Coordinatrice Référent Assistante '
            'Maîtresse Internat Externat Foyer Atelier Ateliers Accueil Cuisine '
            'Réfectoire Lingerie Infirmerie Pharmacie Bureau Salle Jardin '
            'Pavillon Unité Service Étage Rez-de-chaussée Blanchisserie '
            'Menuiserie Maraîchage Conditionnement Restauration Piscine Gymnase '
            'Médiathèque Hôpital Domicile Famille Extérieur Sortie Transfert '
            'Consultation Rendez-vous Hospitalisation Permission Promenade '
            'Activité Animation Équitation Musique Cinéma Courses Marché Toilette '
            'Douche Repas Petit-déjeuner Déjeuner Goûter Dîner Sieste Réunion '
            'Synthèse Transmissions Bilan Planning Effectif Total Liste '
            'Observations Remarques Voir Suite Annulé Reporté Confirmé Prévu '
            'Inconnu')
        .split(' ');

/// Part de [independants] masquée, en listes de [parListe] mots (graine 1820).
Future<double> partMasquee(int parListe) async {
  final mots = [...independants]..shuffle(Random(1820));
  var masques = 0;
  for (var i = 0; i < mots.length; i += parListe) {
    final liste = mots.sublist(i, min(i + parListe, mots.length));
    final sortie = await masque('Présents :\n${liste.join('\n')}');
    masques += '[NOM_'.allMatches(sortie).length;
  }
  return masques / mots.length;
}

void main() {
  const noms = ['Zorvor', 'QUELDA', 'Balzuc'];

  test('les quatre dispositions', () async {
    for (final titre in [
      'Résidents',
      'Présents',
      'Absents',
      'Participants',
      'RÉSIDENTS',
    ]) {
      for (final texte in [
        '$titre : Zorvor, QUELDA et Balzuc',
        '$titre :\nZorvor\nQUELDA\nBalzuc',
        '$titre\n- Zorvor\n- QUELDA\n- Balzuc',
        '$titre\r\nZorvor\r\nQUELDA\r\nBalzuc\r\n',
        'Chambre\t$titre\n1\tZorvor\n2\tQUELDA\n3\tBalzuc',
        '$titre\tZorvor\tQUELDA\tBalzuc',
      ]) {
        aucunNomEnClair(await masque(texte), noms);
      }
    }
  });

  test('un mot seul est masqué aussi', () async {
    aucunNomEnClair(await masque('Absents : Zorvor'), ['Zorvor']);
  });

  test('une annotation derrière le nom ne coupe pas la liste', () async {
    for (final suite in [
      ' (ch. 12)',
      ' ch. 12',
      ' absent',
      ' - sorti',
      ' 82 ans',
      ' : dort',
    ]) {
      aucunNomEnClair(await masque('Présents :\nZorvor$suite\nBalzuc'),
          ['Zorvor', 'Balzuc']);
    }
  });

  test('en tableau, « ch. 12 » ne coupe pas la colonne', () async {
    aucunNomEnClair(
        await masque('Chambre\tRésidents\n1\tZorvor ch. 12\n2\tBalzuc\n'
            '3\tQuelda'),
        ['Zorvor', 'Balzuc', 'Quelda']);
  });

  test('la liste s’arrête au premier élément sans forme de nom', () async {
    final sortie = await masque('Présents :\nZorvor\nrien à signaler\nBalzuc');
    expect(sortie, contains('Balzuc'));
    final apresVide = await masque('Présents :\nZorvor\n\nBalzuc');
    expect(apresVide, contains('Balzuc'));
  });

  test('témoins de la fiche et mots ordinaires : lisibles', () async {
    for (final texte in [
      'Absents : néant',
      'Équipe : nuit',
      'Présents : 12',
      'Participants : voir feuille',
      'Absents : Néant',
      'Équipe : Zorvor',
      'Présents :\nRepas\nSieste\nAnimation',
      // Moins de la moitié passe le filtre : rien n'est pris.
      'Résidents : Cuisine, Néant, Nuit',
    ]) {
      expect(await masque(texte), texte);
    }
  });

  // Le coût est réel : il est plafonné, pas nul (6,9 % en listes de cinq et
  // 23,9 % mot seul à la mesure de la spec).
  test('témoins indépendants : plafonds', () async {
    final listes = await partMasquee(5);
    final seuls = await partMasquee(1);
    printOnFailure('listes $listes, mot seul $seuls');
    print('témoins indépendants masqués : listes de 5 $listes, seuls $seuls');
    expect(independants.length, 150);
    expect(listes, lessThanOrEqualTo(0.12));
    expect(seuls, lessThanOrEqualTo(0.30));
  });

  // Chronométré : un test synchrone n'est pas interrompu par son délai. Avant
  // la garde du séparateur, environ 35 s ; après, quelques millisecondes.
  test('une longue suite de blancs reste rapide', () {
    final blancs = ' ' * 300000;
    const detecteur = ListeSousIntituleDetector();
    final chrono = Stopwatch()..start();
    for (final texte in [
      'Présents : Zorvor${blancs}x',
      'Présents :\nZorvor${blancs}x',
      'Présents$blancs:${blancs}x',
      'Présents\tZorvor${blancs}x',
    ]) {
      detecteur.detect(texte);
    }
    expect(chrono.elapsed, lessThan(const Duration(seconds: 10)));
  });

  test('le mot n’est repris ni dans le texte ni dans le dossier', () async {
    const suite = 'La cuisine ferme. Cuisine propre.';
    final sortie = await masque('Absents : Cuisine\n\n$suite');
    expect(sortie, endsWith(suite));
    final dossier = Dossier();
    await masque('Absents : Cuisine', dossier: dossier);
    expect(await masque(suite, dossier: dossier), suite);
    await masque('Absents : Zorvor', dossier: dossier);
    const revoir = 'Revoir Zorvor ce matin.';
    expect(await masque(revoir, dossier: dossier), revoir);
  });
}
