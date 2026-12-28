import 'package:ecluse_core/ecluse_core.dart';

import 'mot_courant.dart';
import 'mots_neutres.dart';
import 'name_detector.dart';

/// Surnoms écrits à côté d'un nom (P2-1580, tâche 1 de
/// `agent/specs/P2-1567.md`) : « Mme Bresquin « Nat » », « Nat (Mme
/// Bresquin) », « Mme Bresquin, dite Nat », « surnommée Nat ».
///
/// Pourquoi à partir des noms déjà lus, et d'eux seuls : un mot entre
/// guillemets ou devant une parenthèse ne désigne quelqu'un que parce qu'il
/// touche un nom. Seules les formes sûres sont lues ; « X (Y) » et « X = Y »
/// ne le sont pas.
///
/// [estCommune] : une commune n'est pas lue comme un surnom devant une
/// parenthèse.
///
/// [noms] : les entités du texte. Seules celles de type nom servent d'ancre ;
/// les surnoms rendus peuvent recouvrir une entité, à l'appelant de ne garder
/// que ce qui reste en clair.
List<DetectedEntity> surnomsLies(String text, List<DetectedEntity> noms,
    {required bool Function(String mot) estCommune}) {
  final lus = <int, DetectedEntity>{};
  for (final e in noms) {
    if (e.type != EntityType.nom) continue;
    final debut = e.start > _fenetre ? e.start - _fenetre : 0;
    final avant = text.substring(debut, e.start);
    final fin = e.end + _fenetre < text.length ? e.end + _fenetre : text.length;
    final apres = text.substring(e.end, fin);

    void retient(int position, String mot) {
      if (_ordinaire(mot)) return;
      lus[position] = DetectedEntity(
        type: EntityType.nom,
        start: position,
        end: position + mot.length,
        value: mot,
        confidence: 0.6,
      );
    }

    for (final motif in _apresLeNom) {
      final m = motif.firstMatch(apres);
      if (m == null) continue;
      // Le mot (ou son guillemet fermant) termine la lecture.
      final mot = m.namedGroup('s')!;
      retient(e.end + m[0]!.lastIndexOf(mot), mot);
    }
    final cite = _citeDevant.firstMatch(avant);
    if (cite != null) {
      final mot = cite.namedGroup('s')!;
      retient(debut + cite.start + cite[0]!.indexOf(mot), mot);
    }
    final surnomme = _surnommeDevant.firstMatch(avant);
    if (surnomme != null) {
      final mot = surnomme.namedGroup('s')!;
      retient(debut + surnomme.start + surnomme[0]!.lastIndexOf(mot), mot);
    }
    final parenthese = _parentheseOuverte.firstMatch(avant);
    // « Site de Besançon (Karim) » : devant une parenthèse, une commune est le
    // lieu dont on parle, pas le surnom de qui la suit.
    if (parenthese != null &&
        apres.startsWith(')') &&
        !estCommune(parenthese.namedGroup('s')!)) {
      retient(debut + parenthese.start, parenthese.namedGroup('s')!);
    }
  }
  return lus.values.toList();
}

const _fenetre = 80;

const _b = r'[ \t\u00A0\u202F]';

/// Un mot à majuscule, entier.
const _mot = r"(?<s>\p{Lu}[\p{L}\p{M}'’-]*\p{L})(?![\p{L}\p{M}\p{N}_])";
const _ouvre = '[«"“]';
const _ferme = '[»"”]';

RegExp _r(String motif) => RegExp(motif, unicode: true);

/// Motif lu juste derrière le nom.
RegExp _derriere(String motif) => _r('^(?:$motif)');

/// Un mot entre guillemets doit les refermer aussitôt : « dit « Arrêtez de… » »
/// est un propos rapporté, pas un surnom.
final _apresLeNom = [
  _derriere('$_b+$_ouvre$_b*$_mot$_b*$_ferme'),
  _derriere('$_b*,?$_b+dite?$_b+$_ouvre$_b*$_mot$_b*$_ferme'),
  _derriere('$_b*,?$_b+dite?$_b+$_mot'),
  _derriere('$_b*,?(?:$_b+que$_b+l[\'’]on)?$_b+surnomm(?:e|é|ée)$_b+'
      '(?:$_ouvre$_b*)?$_mot'),
];

final _citeDevant = _r('$_ouvre$_b*$_mot$_b*$_ferme$_b+\$');

final _surnommeDevant = _r('[Ss]urnomm(?:e|é|ée)$_b+(?:$_ouvre$_b*)?$_mot'
    '(?:$_b*$_ferme)?$_b*,$_b*\$');

/// « Nat (Mme Bresquin) » : ce qui précède le nom dans la parenthèse.
final _parentheseOuverte = _r(r'(?<![\p{L}\p{M}\p{N}_.@-])'
    '$_mot$_b*\\($_b*(?:(?:Mme|M\\.|Mlle|Madame|Monsieur|Dr|Pr|Me)$_b+)?\$');

/// Fonctions, liens de parenté et mots d'écrit qui sont aussi des patronymes de
/// l'Insee : le vocabulaire courant, qui les exclut, ne les arrête pas.
const _roles = {
  'accueil', 'adjoint', 'adjointe', 'aide', 'aidant', 'aidante', 'ami', //
  'amie', 'appel', 'arrêtez', 'attention', 'avis', 'avocat', 'avocate', //
  'bâtiment', 'bonjour', 'cadre', 'chambre', 'compagne', 'compagnon', //
  'confidentiel', 'demande', 'docteur', 'docteure', 'équipe', 'femme', //
  'fille', 'fils', 'foyer', 'frère', 'frangin', 'gérant', 'gérante', //
  'gouvernante', 'hôpital', 'juin', 'kiné', 'lit', 'lundi', 'maire', 'mai', //
  'maman', 'mamie', 'mandataire', 'mardi', 'mari', 'médecin', 'merci', //
  'matin', 'neveu', 'nièce', 'nord', 'notaire', 'papa', 'papi', //
  'personne', 'point', 'pôle', 'président', 'présidente', 'rappel', //
  'refus', 'résidence', 'retour', 'salle', 'signataire', 'soeur', 'sœur', //
  'soir', 'sud', 'tata', 'témoin', 'tonton', 'trésorier', 'tuteur', //
  'tutrice', 'urgent', 'victime', 'voisin', 'voisine', 'janvier', //
  'abbé', 'aile', 'aîné', 'apprenti', 'aumônier', 'bureau', 'cadet', //
  'caisse', 'copain', 'copine', 'cousin', 'cuisine', 'cuisinier', 'curé', //
  'doyen', 'école', 'ergo', 'expert', 'garde', 'gendre', 'greffier', //
  'huissier', 'intérim', 'jardin', 'juge', 'junior', 'kine', 'labo', //
  'mairie', 'maison', 'oncle', 'parrain', 'patron', 'pavillon', //
  'podologue', 'police', 'policier', 'pompier', 'poste', 'psy', 'sage', //
  'salon', 'senior', 'taxi', 'usine', 'veille', 'vendeur', 'villa', //
};

/// Jours, mois, organismes, étiquettes de formulaire et mots rencontrés à la
/// place d'un surnom par la sonde de #2224 (décision 372), sans accent. La
/// liste est fermée : un mot qu'elle ignore reste masqué à tort.
const _jamaisSurnom = {
  // Jours, mois, fête.
  'lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche',
  'janvier', 'fevrier', 'mars', 'avril', 'mai', 'juin', 'juillet', 'aout',
  'septembre', 'octobre', 'novembre', 'decembre', 'paques',
  // Sigles et organismes écrits en casse de titre.
  'samu', 'smur', 'savs', 'sessad', 'itep', 'cada', 'chrs', 'rh', 'drh',
  'caf', 'cpam', 'cnam', 'cnav', 'cram', 'msa', 'urssaf', 'ars', 'ddets',
  'dreets', 'ddcs', 'ofii', 'ase', 'pjj', 'pmi', 'cmp', 'cmpp', 'camsp',
  // Étiquettes.
  'tel', 'telephone', 'portable', 'mail', 'email', 'courriel', 'fax', 'nir',
  'nee', 'ne', 'domicile', 'adresse', 'nom', 'prenom', 'signe', 'expediteur',
  'destinataire',
  // Mots d'usage, documents, services, produits et lieux.
  'aie', 'alerte', 'valide', 'stop', 'clos', 'voir', 'arrive', 'presente',
  'brouillon', 'devis', 'annexe', 'dossier', 'courrier', 'classeur',
  'formulaire', 'protocole', 'logiciel', 'projet', 'regime', 'atelier',
  // Sigles d'étiquette et d'écrit, à une seule capitale (2e sonde de #2224).
  'gsm', 'iban', 'bic', 'rib', 'rpps', 'adeli', 'immat', 'obs', 'ref', 'uhr',
  'usld', 'mjpm', 'bmr', 'pasa', 'ircem',
  'cerfa', 'netsoins', 'horizon', 'vitale', 'mixe', 'braden', 'scrabble',
  'doliprane', 'lovenox', 'levothyrox', 'alzheimer', 'cardiologie',
  'chirurgie', 'maternite', 'menuiserie', 'glycines', 'tilleuls', 'mimosas',
  'planoise', 'palente', 'pont-de-roide', 'belle-fille', 'coordonnatrice',
};

/// Lettres accentuées écrites en deux signes (forme décomposée, courante dans
/// un texte copié d'un PDF) et la lettre unique qu'elles valent.
const _composees = {
  'a\u0300': 'à', 'a\u0302': 'â', 'a\u0308': 'ä', 'c\u0327': 'ç', //
  'e\u0300': 'è', 'e\u0301': 'é', 'e\u0302': 'ê', 'e\u0308': 'ë',
  'i\u0302': 'î', 'i\u0308': 'ï', 'o\u0302': 'ô', 'o\u0308': 'ö',
  'u\u0300': 'ù', 'u\u0302': 'û', 'u\u0308': 'ü',
  'A\u0300': 'À', 'A\u0302': 'Â', 'C\u0327': 'Ç', 'E\u0300': 'È', //
  'E\u0301': 'É', 'E\u0302': 'Ê', 'E\u0308': 'Ë', 'I\u0302': 'Î',
  'O\u0302': 'Ô',
};

final _decomposee = RegExp('[aceiouACEIO][\u0300-\u0327]');

String _compose(String mot) =>
    mot.replaceAllMapped(_decomposee, (m) => _composees[m[0]] ?? m[0]!);

/// Vrai si [ecrit] n'est pas un surnom : sigle, mot grammatical ou courant,
/// fonction.
bool _ordinaire(String ecrit) {
  // Les listes sont écrites en lettres uniques : sans cela, « Août » ou
  // « Née » décomposés leur échappent. Seule la comparaison change, pas la
  // position lue dans le texte.
  final mot = _compose(ecrit);
  final bas = mot.toLowerCase();
  // « JP » est un surnom ; « DRH » ou « AS » n'en sont pas.
  if (mot.length > 2 && mot == mot.toUpperCase()) return true;
  if (_jamaisSurnom.contains(_sansAccent(bas))) return true;
  // Un sigle écrit avec la seule capitale initiale : « Ssiad », « Ehpad ».
  // « Eva » reste un prénom, malgré l'échelle « EVA ».
  if (bas != 'eva' && NameDetector.estSigleExclu(mot)) return true;
  return _roles.contains(bas) ||
      estMotCourant(_sansAccent(bas), aussiEs: true) ||
      estMotNeutre(bas) ||
      NameDetector.estGrammatical(mot) ||
      NameDetector.estMotDeFichier(mot) ||
      NameDetector.estCiviliteDeGenre(mot) ||
      NameDetector.estTitreProfessionnel(mot);
}

String _sansAccent(String mot) {
  const accentues = 'àâäéèêëîïôöùûüç';
  const nus = 'aaaeeeeiioouuuc';
  final sortie = StringBuffer();
  for (final c in mot.split('')) {
    final i = accentues.indexOf(c);
    sortie.write(i < 0 ? c : nus[i]);
  }
  return sortie.toString();
}
