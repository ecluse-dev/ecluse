import 'package:ecluse_core/ecluse_core.dart';

import '../union_de_lectures.dart';
import 'email_detector.dart';
import 'name_detector.dart';

/// Une adresse ou un établissement s'arrête devant une civilité (P2-1752).
///
/// « vu au 12 rue des Lilas Mme Talnedon » : l'adresse emportait « Mme
/// Talnedon ». Le nom était bien masqué sur place, mais le `Dossier` ne
/// l'apprenait pas, et il repartait en clair à la mention suivante.
///
/// L'empan n'est coupé que si **rien ne repart en clair** : la civilité suit un
/// mot du nom (« rue du Docteur Roux », « EHPAD Mme de Sévigné » restent
/// entiers), et le détecteur de noms couvre tout ce qui vient après elle, au
/// code postal et à sa commune près, qui restent masqués comme adresse.
///
/// Règle « qui remplace » (P2-1884) : éteinte hors de la façade, qui réunit sa
/// lecture à celle faite sans elle. Rien de ce qui était masqué ne change ; le
/// dossier apprend en plus le nom.
List<DetectedEntity> arretDevantCivilite(
    String text, List<DetectedEntity> lues) {
  if (!remplacementsActifs) return lues;
  List<DetectedEntity>? sortie;
  for (var i = 0; i < lues.length; i++) {
    final morceaux = _coupe(text, lues[i]);
    if (morceaux == null) {
      sortie?.add(lues[i]);
    } else {
      signaleRemplacement();
      sortie ??= lues.sublist(0, i);
      sortie.addAll(morceaux);
    }
  }
  return sortie ?? lues;
}

/// Civilité suivie d'un mot à majuscule. Le groupe 1 est la civilité.
final RegExp _civilite = RegExp(
  r"(?<![\p{L}\p{N}'’-])"
  r'(M\.|(?:M|Mr|Mme|MME|Mlle|MLLE|Madame|MADAME|Monsieur|MONSIEUR|'
  r'Mademoiselle|MADEMOISELLE|Dr|Docteur|Pr|Professeur)(?![\p{L}\p{N}])\.?)'
  r'[ \t\u00A0\u202F]*(?=\p{Lu})',
  unicode: true,
);

/// Dernier mot avant la civilité.
final RegExp _motAvant = RegExp(
    r"(\p{L}+)['’]?[ \t\u00A0\u202F]*[,–-]?[ \t\u00A0\u202F]*$",
    unicode: true);

/// Après l'un de ces mots, la civilité fait partie du nom de la voie ou de
/// l'établissement.
const Set<String> _avantUnNomPropre = {
  'de', 'du', 'des', 'd', 'la', 'le', 'les', 'l', 'au', 'aux', 'à', 'en', //
  'sur', 'et', 'saint', 'sainte',
  'rue', 'avenue', 'av', 'boulevard', 'bd', 'bvd', 'chemin', 'impasse',
  'allée', 'allee', 'place', 'route', 'rte', 'quai', 'square', 'passage',
  'cours', 'lotissement', 'chaussée', 'chaussee', 'faubourg', 'fbg',
  'esplanade', 'villa', 'hameau', 'cité', 'cite', 'sentier', 'ruelle',
  'traverse', 'venelle', 'parvis', 'promenade', 'montée', 'montee', 'clos',
  'foyer', 'résidence', 'residence', 'ime', 'itep', 'esat', 'ehpad', 'mas',
  'fam', 'centre', 'hospitalier', 'ch', 'chu', 'ssiad', 'clinique', 'hôpital',
  'hopital', 'lycée', 'lycee', 'collège', 'college', 'école', 'ecole',
  'institut', 'pavillon', 'maison',
};

final RegExp _nomPuisVirgule = RegExp(
    r"^(?:\p{Lu}[\p{L}\p{M}'’-]*[ \t\u00A0\u202F]*){1,4},",
    unicode: true);
final RegExp _codePostal = RegExp(r'(?<!\d)\d{5}(?!\d)');
final RegExp _lettreOuChiffre = RegExp(r'[\p{L}\p{N}]', unicode: true);
final RegExp _separateur = RegExp(r'[\s,–-]');

/// Ce qui est relu derrière l'empan pour lire le nom en entier.
const int _apres = 60;

/// Vrai si un nom commencé avant [e], sur sa ligne, déborde sur lui
/// (« VAUVALLIN Claude CHU … Mr X »). L'empan entier le rognait ; coupé, le
/// dossier apprendrait « VAUVALLIN Claude CHU » et plus le patronyme.
bool _nomAvaleLaTete(String text, DetectedEntity e) {
  if (e.start == 0) return false;
  var debut = text.lastIndexOf('\n', e.start - 1) + 1;
  if (e.start - debut > _avant) debut = e.start - _avant;
  final fin = e.end + _apres < text.length ? e.end + _apres : text.length;
  return const NameDetector()
      .detect(text.substring(debut, fin))
      .any((n) => debut + n.start < e.start && debut + n.end > e.start);
}

/// Ce qui est relu devant l'empan, dans la ligne.
const int _avant = 120;

List<DetectedEntity>? _coupe(String text, DetectedEntity e) {
  for (final m in _civilite.allMatches(e.value)) {
    final avant = _motAvant.firstMatch(e.value.substring(0, m.start));
    if (avant == null ||
        _avantUnNomPropre.contains(avant.group(1)!.toLowerCase())) {
      continue;
    }
    if (_nomAvaleLaTete(text, e)) return null;
    final civilite = e.start + m.start;
    final suite = e.start + m.end;
    // « M » sans point devant « NOM, Prénom » : la fenêtre relue et le texte
    // entier n'y lisent pas le même nom, et le patronyme repartirait en clair.
    if (m.group(1) == 'M' &&
        _nomPuisVirgule.hasMatch(text.substring(suite,
            suite + _apres < text.length ? suite + _apres : text.length))) {
      continue;
    }
    final cp = _codePostal.firstMatch(text.substring(suite, e.end));
    final finDuNom = cp == null ? e.end : suite + cp.start;
    final fenetre = text.substring(
        civilite, e.end + _apres < text.length ? e.end + _apres : text.length);
    final noms = const NameDetector().detect(fenetre);
    bool masque(int de, int a) {
      for (var i = de; i < a; i++) {
        if (_lettreOuChiffre.hasMatch(text[i]) &&
            !noms.any((n) => n.start <= i - civilite && i - civilite < n.end)) {
          return false;
        }
      }
      return true;
    }

    if (!masque(suite, finDuNom)) continue;
    // Un courriel collé au nom l'emporte sur lui à la fin : l'initiale qui le
    // précède (« Pr C. Nom-prenom@… ») resterait seule, en clair.
    final courriels = const EmailDetector().detect(fenetre);
    if (noms.any((n) =>
        n.start <= suite - civilite &&
        courriels.any((c) => c.start < n.end && c.end > n.start))) {
      continue;
    }
    // « Dr » n'entre pas toujours dans le nom : il reste alors dans l'empan,
    // pour qu'aucun caractère masqué ne redevienne lisible.
    final finCivilite = civilite + m.group(1)!.length;
    var fin = masque(civilite, finCivilite) ? civilite : finCivilite;
    while (fin > e.start && _separateur.hasMatch(text[fin - 1])) {
      fin--;
    }
    DetectedEntity partie(int start, int end) => DetectedEntity(
          type: e.type,
          start: start,
          end: end,
          value: text.substring(start, end),
          confidence: e.confidence,
          tier: e.tier,
          provenance: e.provenance,
        );
    return [
      partie(e.start, fin),
      if (cp != null) partie(suite + cp.start, e.end),
    ];
  }
  return null;
}
