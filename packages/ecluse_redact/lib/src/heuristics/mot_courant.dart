import 'vocabulaire_courant.dart';

/// Noms de famille et prénoms des fichiers de l'Insee qu'un « s », un « e » ou
/// un « es » ôté ramène à un mot du vocabulaire courant (« Chèze », « Gardère »,
/// « Doise »). L'accord ne les rend pas lisibles (P2-1251). Liste tenue complète
/// par `test/mot_courant_accord_insee_test.dart`, qui relit les trois fichiers.
final Set<String> _nomsSousAccord = {
  ...('admete admise avertis birthe bombe bordere borderes carrese celle celles '
          'chante cheze colore decae decas dedies designe deste diffe doise donce '
          'eurose finale future gardere garderes hiere inquiete iteme jeune lastes '
          'lente lentes masquere matche munie munis norme oublie pantalone parmis '
          'partie patche patros peinte perseverante pluies poole preve rares recule '
          'rende renvoise serais servie servies siene sinke sizes skills sondes '
          'speciale sportes taite teles tiers toutee trope vocale')
      .split(' '),
};

/// [mot] est-il un mot ordinaire, tel quel ou accordé ? En minuscules sans
/// accent. [aussiEs] essaie aussi l'accord « es ».
bool estMotCourant(String mot, {bool aussiEs = false}) {
  if (vocabulaireCourant.contains(mot)) return true;
  if (_nomsSousAccord.contains(mot)) return false;
  return [
    's',
    'e',
    if (aussiEs) 'es',
  ].any((fin) =>
      mot.endsWith(fin) &&
      vocabulaireCourant.contains(mot.substring(0, mot.length - fin.length)));
}
