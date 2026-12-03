import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Commune qui atteint le plafond de quatre mots et se poursuit après un mot de
/// liaison (P2-351, décision du 3 décembre, point 28).
///
/// Le motif prend un mot de commune puis trois au plus. Quand ce plafond tombe
/// sur un nom plus long (« SAINT FELIX DE EILLAC ET MORTEMART », « ESCUEILLENS
/// ET IAINT JUST DE BELENGARD »), la fin du nom restait en clair : fuite
/// partielle, la seule borne sûre est de **prolonger**, jamais de raccourcir. Le
/// signal est structurel (aucun lexique) : nom déjà long (quatre mots depuis le
/// code postal, sur la même ligne), puis un mot de liaison suivi d'un mot à
/// majuscule initiale. Un mot qui n'est pas une liaison après le plafond
/// (« LAVAL D AURELLE ») reste une limite, chiffrée dans `LIMITES.md`.
///
/// Textes synthétiques (fautes de frappe comprises, comme le corpus des
/// écritures hors référentiel).
void main() {
  const prolonges = [
    // Plafond atteint, puis « ET » + mot.
    '24499 SAINT FELIX DE EILLAC ET MORTEMART',
    '70440 ROCHE SUR LINETTE ET SORANS LES CORDIERS',
    // Plafond atteint, puis « DE » + mot (les mots DE, DU, DES, AU, AUX ne sont
    // admis qu'ici, jamais pour un nom court).
    '11171 ESCUEILLENS ET IAINT JUST DE BELENGARD',
    '12436 SAINT GENEZ D OLT ET D AUBRAC',
    // Casse ordinaire, plafond atteint.
    '10669 Villeneuve Sur Saint Remy et Mont Blanc',
  ];
  for (final texte in prolonges) {
    test('prolongée jusqu\'à la fin du nom : $texte', () async {
      final r = await Ecluse.redact('Courrier à :\n$texte\nMerci.');
      expect(r.maskedText, 'Courrier à :\n[ADRESSE_1]\nMerci.',
          reason: r.maskedText);
      expect(Ecluse.restore(r.maskedText, r.mapping), contains('\n$texte\n'));
    });
  }

  // Jamais moins masqué qu'avant, et rien ne change quand le nom est court ou
  // quand le mot qui suit le plafond n'est pas une liaison.
  const inchanges = {
    // Nom court : « ET » + mot reste du texte (épinglé depuis P2-181).
    '70000 Vesoul et Besançon': '[ADRESSE_1] et Besançon',
    '25000 BESANÇON ET ENVIRONS DU GRAND EST': '[ADRESSE_1] GRAND EST',
    '70000 VESOUL SERVICE DES ADMISSIONS BATIMENT B': '[ADRESSE_1] BATIMENT B',
    // Plafond atteint, mais le mot suivant n'est pas une liaison.
    '07590 SAINT LAURENT LES BAINS LAVAL D AURELLE':
        '[ADRESSE_1] LAVAL D AURELLE',
    // Liaison en minuscules devant un mot en minuscules : pas un nom.
    '25000 BESANÇON LES BAINS ET de la ville': '[ADRESSE_1] de la ville',
    // Limites chiffrées dans `LIMITES.md` : la prolongation ne devine pas.
    // Nom coupé sur un « DE » final, nom court suivi d'une liaison en minuscules.
    '08205 SAIWT LAMBERT ET MONT DE JEUX': '[ADRESSE_1] JEUX',
    '10669 Villers Chemin et Mont lès Étrelles':
        '[ADRESSE_1] et Mont lès Étrelles',
  };
  inchanges.forEach((texte, attendu) {
    test('inchangé : $texte', () async {
      final r = await Ecluse.redact('Dépôt :\n$texte\nMerci.');
      expect(r.maskedText, 'Dépôt :\n$attendu\nMerci.', reason: r.maskedText);
    });
  });

  // Principe 0 : la prolongation ne doit jamais avaler le début d'un nom ou
  // d'un établissement voisin. L'adresse plus longue l'emporterait au chevauchement
  // et la fin du nom resterait en clair (« [ADRESSE_1] Verdier »). Mesuré avant
  // la garde : 4 fuites sur ces six textes.
  const voisins = {
    'Dépôt :\n24499 SAINT FELIX DE EILLAC ET Sophie Verdier rappelle.\nMerci.':
        'Verdier',
    'Dépôt :\n24499 SAINT FELIX DE EILLAC ET SOPHIE VERDIER\nMerci.': 'VERDIER',
    'Dépôt :\n24499 Saint Felix de Eillac et Marie Curie Hôpital\nMerci.':
        'Curie',
    'Dépôt :\n24499 SAINT FELIX DE EILLAC DE Jean Moulin\nMerci.': 'Moulin',
    'Dépôt :\n24499 SAINT FELIX DE EILLAC ET CLINIQUE DU PARC\nMerci.': 'PARC',
    'Dépôt :\n24499 Saint Felix de Eillac et Mme Verdier habite ici.\nMerci.':
        'Verdier',
  };
  voisins.forEach((texte, valeur) {
    test(
        'un nom ou un établissement voisin reste masqué : '
        '${texte.replaceAll('\n', '⏎')}', () async {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, isNot(contains(valeur)), reason: r.maskedText);
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  });

  test('un saut de ligne arrête la prolongation', () async {
    final r = await Ecluse.redact(
        'Dépôt :\n24499 SAINT FELIX DE EILLAC\nET MORTEMART\nMerci.');
    expect(r.maskedText, 'Dépôt :\n[ADRESSE_1]\nET MORTEMART\nMerci.',
        reason: r.maskedText);
  });
}
