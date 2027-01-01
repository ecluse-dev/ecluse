import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1774 : « Vve » et « fratrie » comme indices. Noms inventés.
void main() {
  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  test('le nom est masqué', () async {
    for (final nom in ['Brilirc', 'Druvarc', 'Kermolin', 'Zelmorc', 'Pochet']) {
      for (final texte in [
        'Chambre | Occupant\n4 | Vve $nom',
        'Point sur la fratrie $nom avant vendredi.',
        'Vu avec Vve. $nom ce matin.',
      ]) {
        expect(await masque(texte), isNot(contains(nom)), reason: texte);
      }
    }
  });

  test('un mot d’usage reste lisible', () async {
    for (final texte in [
      'Fratrie Placée depuis mars.',
      'La fratrie Accueillie hier va bien.',
      'Fratrie Au complet.',
      'Fratrie Séparée.',
      'Vve Décédée.',
      'Chez les Aînés, atelier mardi.',
      'Chez les Petits, la sieste est à 13h.',
    ]) {
      expect(await masque(texte), texte);
    }
  });

  // Sonde de #2480 : l'indice ne doit rien retirer à ce qu'une autre règle lit.
  test('le patronyme repris seul reste masqué', () async {
    for (final nom in ['Pochet', 'Delorgue', 'Kerbrat', 'Vorlinet']) {
      for (final texte in [
        'Vve $nom Anne. Anne dort, ${nom.toLowerCase()} aussi.',
        'Vve $nom Paul est là. Puis ${nom.toLowerCase()} sort.',
      ]) {
        expect((await masque(texte)).toLowerCase(),
            isNot(contains(nom.toLowerCase())),
            reason: texte);
      }
      final dossier = Dossier();
      await Ecluse.redact('Vve $nom Marie', dossier: dossier);
      final r =
          await Ecluse.redact('Vu ${nom.toLowerCase()}.', dossier: dossier);
      expect(r.maskedText.toLowerCase(), isNot(contains(nom.toLowerCase())),
          reason: nom);
    }
  });

  test('le troisième mot d’un nom reste masqué', () async {
    for (final texte in [
      'Vve Delorgue Marie Zorvor arrive.',
      'La fratrie Delorgue Marie Zorvor arrive.',
      'la fratrie Pochet Paul de Kerbrat arrive.',
    ]) {
      final sortie = await masque(texte);
      expect(sortie, isNot(contains('Zorvor')), reason: texte);
      expect(sortie, isNot(contains('Kerbrat')), reason: texte);
    }
  });

  test('un jour, un mois ou un pronom n’est pas un nom', () async {
    for (final texte in [
      'Entretien avec la fratrie Lundi prochain.',
      'Point sur la fratrie Mars dernier.',
      'Avec la fratrie Il faut attendre.',
      'Fratrie Merci de confirmer.',
    ]) {
      expect(await masque(texte), texte);
    }
    expect(await masque('Vve Pochet Lundi 12 mars'), contains('Lundi'));
  });

  // Pilote sur #2480 : mots d'usage, réponses de formulaire et sigles.
  test('une réponse de formulaire ou un sigle reste lisible', () async {
    for (final texte in [
      'Fratrie  Unique',
      'Fratrie  RAS',
      'Fratrie  NC',
      'Fratrie   Néant',
      'Fratrie  Trois enfants',
      'Fratrie Maternelle',
      'Fratrie Complexe',
      'Fratrie Jumeaux',
      'Dossier fratrie MDPH',
      'Réunion fratrie CMP',
      'Vve Depuis 2003',
      'Vve Sans enfant',
      'Vve GIR 4',
      'Vve APA',
    ]) {
      expect(await masque(texte), texte);
    }
  });

  test('un nombre ou une étiquette derrière le nom reste hors du nom',
      () async {
    expect(await masque('Vve Pochet RPPS10004582135'),
        allOf(isNot(contains('Pochet')), contains('RPPS[')));
    expect(await masque('Vve Port06-12-34-56-78'), 'Vve Port[TELEPHONE_1]');
    expect(await masque('Vve Matricule A4587213'), contains('Matricule'));
    expect(await masque('Vve Pochet Tutelle. Voir Tutelle.'),
        'Vve [NOM_1] Tutelle. Voir Tutelle.');
    expect(await masque('Vve Le Goff arrive.'), isNot(contains('Goff')));
    expect(await masque('Vve ROUX arrive.'), isNot(contains('ROUX')));
  });
}
