import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1850 (décision 417) : le patronyme seul derrière un mot d'unité.
/// Noms inventés.
void main() {
  Future<String> masque(String t) async => (await Ecluse.redact(t)).maskedText;

  test('le nom derrière chaque mot d’unité est masqué', () async {
    for (final unite in [
      'l’unité', 'l’Unité', 'le service', 'l’aile', 'le bâtiment', //
      'le pavillon', 'le secteur',
    ]) {
      final sortie = await masque('Transfert vers $unite Zorbel demain.');
      expect(sortie, 'Transfert vers $unite [NOM_1] demain.', reason: unite);
    }
  });

  test('« l’UHR Zorbel » reste masqué (règle d’établissement)', () async {
    expect(await masque('Transfert vers l’UHR Zorbel demain.'),
        isNot(contains('Zorbel')));
  });

  test('positions, restauration exacte, nom composé', () async {
    const t = 'Admis à l’unité Zorbel-Quorvaux depuis lundi.';
    final r = await Ecluse.redact(t);
    final e = r.entities.single;
    expect(t.substring(e.start, e.end), 'Zorbel-Quorvaux');
    expect(Ecluse.restore(r.maskedText, r.mapping), t);
  });

  test('vocabulaire courant, points cardinaux, spécialités : lisibles',
      () async {
    for (final t in [
      'le secteur Nord',
      'l’aile Sud',
      'le secteur Est',
      'le pavillon Ouest',
      'le service Orthopédie',
      'le service Pédiatrie',
      'l’unité Gériatrie',
      'le service Logistique',
      'le service Qualité',
      'le service de cardiologie',
      'le service technique',
      'l’unité Gastro-Entérologie',
    ]) {
      expect(await masque('Retour de $t ce soir.'), 'Retour de $t ce soir.');
    }
  });

  test('étiquette suivie de sa donnée : l’étiquette reste lisible', () async {
    for (final t in [
      'Nom de l’unité Tél 06 39 98 12 34',
      'Numéro de service Date : 12/03/2026',
      'Chef de service Nom Prénom',
      'Code de service Libellé',
      'Nom de l’unité Chambre 12',
      'Nom de l’unité Ville Besançon',
      'Nom de service Âge 82 ans',
      'Téléphone du service Poste 4512',
      'Nom de l’unité Date d’entrée 12/03/2026',
    ]) {
      expect(await masque(t), isNot(contains('[NOM_')), reason: t);
    }
  });

  test('spécialités relevées par la sonde, jours, mois, fêtes : lisibles',
      () async {
    for (final t in [
      'le service Kinésithérapie',
      'le service Ergothérapie',
      'le service Orthophonie',
      'le service Diététique',
      'le service Blanchisserie',
      'le service Cuisine',
      'le service Accueil',
      'l’unité Pédopsychiatrie',
      'l’unité Palliative',
      'le service Réadaptation',
      'le planning du service Lundi',
      'les congés au service Août',
      'la fête du pavillon Pâques',
      'l’aile Nord-Est',
    ]) {
      expect(await masque('Retour de $t ce soir.'), 'Retour de $t ce soir.');
    }
  });

  test('sonde de #2530, second tour : étiquettes et services lisibles',
      () async {
    for (final t in [
      'Code de l’Unité Fonctionnelle : 4012',
      'N° de Service Prescripteur : 12',
      'Nom de l’unité Cadre : 12',
      'Nom de l’unité Bip : 12',
      'Nom de l’unité Ligne : 12',
      'Le service Bloc rappelle.',
      'Le service Psychogériatrie rappelle.',
      'Le service Brancardage rappelle.',
      'Le service Soins-Palliatifs rappelle.',
      'Le service Médico-Social rappelle.',
    ]) {
      expect(await masque(t), t);
    }
    expect(await masque('Responsable du Service Émetteur : Mme Brivanne'),
        'Responsable du Service Émetteur : [NOM_1]');
  });

  test('« unité » et « bâtiment » en accents décomposés', () async {
    const unite = 'unite\u0301';
    const batiment = 'ba\u0302timent';
    expect(await masque('Vu à l’$unite Zorbel.'), 'Vu à l’$unite [NOM_1].');
    expect(await masque('Vu au $batiment Zorbel.'), 'Vu au $batiment [NOM_1].');
    // Un nom ou une spécialité décomposés : jamais coupés au milieu.
    expect(await masque('Vu au service Zorbe\u0301lan.'),
        'Vu au service [NOM_1].');
    const specialite = 'Vu au service Kine\u0301sithe\u0301rapie.';
    expect(await masque(specialite), specialite);
  });

  test('capitale sans déterminant : étiquette, lisible', () async {
    for (final t in [
      'Unité Fonctionnelle : 4012',
      'Service Prescripteur : pharmacie',
      'Le service Les Urgences ferme.',
      'Une unité Alzheimer ouvrira.',
    ]) {
      expect(await masque(t), t);
    }
    expect(await masque('Vu à l’Unité Zorbel.'), 'Vu à l’Unité [NOM_1].');
  });

  test('ni le texte ni le dossier ne l’apprennent', () async {
    final d = Dossier();
    final un = await Ecluse.redact(
        'Admis à l’unité Zorbel. Zorbel est un grand bâtiment.',
        dossier: d);
    expect(un.maskedText, contains('Zorbel est un grand'));
    final deux = await Ecluse.redact('Zorbel ferme lundi.', dossier: d);
    expect(deux.maskedText, 'Zorbel ferme lundi.');
  });

  test('un nom déjà appris reste repris', () async {
    final d = Dossier();
    await Ecluse.redact('Mme Quorvaux est arrivée.', dossier: d);
    final r = await Ecluse.redact('Elle part en unité Quorvaux.', dossier: d);
    expect(r.maskedText, isNot(contains('Quorvaux')));
  });
}
