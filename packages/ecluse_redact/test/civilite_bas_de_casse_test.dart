import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1721 : civilité en minuscules ou « DR » devant un mot à capitale.
/// Noms inventés par syllabes, comme ceux de la mesure P2-1714.
void main() {
  Future<String> masque(String texte) async =>
      (await Ecluse.redact(texte)).maskedText;

  const formes = ['dr', 'dr.', 'DR', 'pr', 'mlle', 'mme', 'mr', 'm.'];

  test('le nom est masqué, la civilité reste lisible', () async {
    for (final f in formes) {
      expect(await masque('Vu avec $f Zelgof à 14 h.'),
          'Vu avec $f [NOM_1] à 14 h.');
    }
  });

  test('la position est celle du nom seul', () async {
    const texte = 'Vu avec mme Zelgof à 14 h.';
    final e = (await Ecluse.redact(texte)).entities.single;
    expect((e.start, e.end), (12, 18));
  });

  test('les vingt patronymes les plus portés sont masqués', () async {
    const noms = 'Martin Bernard Thomas Petit Robert Richard Durand Dubois '
        'Moreau Laurent Simon Michel Lefebvre Leroy Roux David Bertrand '
        'Morel Fournier Girard';
    for (final n in noms.split(' ')) {
      expect(await masque('Vu avec mme $n à 14 h.'), isNot(contains(n)));
    }
  });

  test('deux mots, particule, initiale et reprise dans le texte', () async {
    expect(
        await masque('mr Zelgof Quorvaux passe.'), 'mr [NOM_1] [NOM_2] passe.');
    expect(await masque('mme de Quorvaux passe.'), 'mme [NOM_1] passe.');
    expect(await masque('dr A. Zelgof passe.'), 'dr A. [NOM_1] passe.');
    expect(await masque('mme Zelgof dort. Zelgof va bien.'),
        'mme [NOM_1] dort. [NOM_1] va bien.');
  });

  test('restent lisibles', () async {
    for (final texte in [
      'Le dr de garde passe.',
      'Appeler dr Garde avant midi.',
      'Appeler pr Bilan avant midi.',
      'Appeler pr Belfort avant midi.',
      'Appeler mme Coordinateur avant midi.',
      'Appeler DR Préfecture avant midi.',
      'Marche 200 m. Zelgof suit.',
    ]) {
      expect(await masque(texte), texte);
    }
  });

  test('le dossier n’apprend pas un mot lu derrière « pr »', () async {
    final dossier = Dossier();
    await Ecluse.redact('rdv pr Doliprane demain.', dossier: dossier);
    final suite =
        await Ecluse.redact('Le Doliprane est noté.', dossier: dossier);
    expect(suite.maskedText, 'Le Doliprane est noté.');
    dossier.fermer();
  });

  test('derrière « pr », le mot n’est pas repris ailleurs (P2-1746)', () async {
    expect(await masque('rdv pr Doliprane. Le Doliprane est donné.'),
        'rdv pr [NOM_1]. Le Doliprane est donné.');
    expect(await masque('Vu pr Zelgof Quorvaux. Quorvaux sort.'),
        'Vu pr [NOM_1] [NOM_2]. Quorvaux sort.');
    // Une autre civilité le prouve : la reprise vaut alors pour tout le texte.
    expect(await masque('mme Zelgof dort. pr Zelgof aussi. Zelgof va bien.'),
        'mme [NOM_1] dort. pr [NOM_1] aussi. [NOM_1] va bien.');
  });

  test(
      'une étiquette suivie de « : » et d’une donnée n’est pas un nom (P2-1746)',
      () async {
    for (final f in formes) {
      for (final e in ['Tél', 'Fax', 'Mail', 'Port', 'Bip', 'Poste']) {
        for (final suite in ['', ' 4521', '\nvoir la fiche.']) {
          final m = await masque('Appeler $f $e :$suite');
          expect(m, contains('$e :'), reason: m);
        }
      }
    }
    // Un patronyme suivi de « : » reste masqué.
    expect(await masque('Appeler dr Zelgof : urgent.'),
        'Appeler dr [NOM_1] : urgent.');
  });

  // Sonde : « Tel », « Adeli » ou « Nir » suivis de mots peuvent être des noms.
  test('une étiquette homonyme d’un patronyme suivie de mots est masquée',
      () async {
    for (final nom in ['Tel', 'Tél', 'Adeli', 'Nir', 'Finess']) {
      final m = await masque('Transmis à mme $nom : absente. $nom rappellera.');
      expect(m, isNot(contains(nom)), reason: m);
    }
  });
}
