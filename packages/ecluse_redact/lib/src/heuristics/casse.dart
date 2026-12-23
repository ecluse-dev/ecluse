/// Casse d'un texte, pour choisir les détecteurs qui s'y appliquent
/// (P2-138).
///
/// Les détecteurs habituels reconnaissent un nom, une commune ou un
/// établissement à sa majuscule initiale. Un texte qui n'en porte pas — tout
/// en minuscules, tout en capitales, ou en « casse de phrase » (seule la
/// première lettre de la phrase est en majuscule : « Rdv avec m. julien
/// chevrier ») — passe par des détecteurs dédiés. La casse de phrase est la
/// plus courante (saisie rapide, correcteur qui ne capitalise que le début) :
/// avant P2-138, seul le texte **sans aucune** majuscule était traité, et la
/// fuite globale du corpus réaliste en casse de phrase était de 61,9 %.
///
/// Interne au paquet : non exporté par `ecluse_redact.dart`.
enum CasseTexte {
  /// Des majuscules hors début de phrase : noms propres probablement
  /// capitalisés, détecteurs habituels.
  ordinaire,

  /// Aucune majuscule, ou seulement en début de phrase, de ligne ou dans un
  /// sigle (« SSIAD »). Une majuscule après une abréviation (« M. Dupont »)
  /// est celle d'un nom propre : casse ordinaire.
  minuscules,

  /// Aucune minuscule.
  capitales,
}

final RegExp _majuscule = RegExp(r'\p{Lu}', unicode: true);
final RegExp _minuscule = RegExp(r'\p{Ll}', unicode: true);
final RegExp _mot = RegExp(r"[\p{L}][\p{L}'’-]*", unicode: true);

/// Avant un mot en début de phrase : début du texte, fin de phrase (. ! ? :
/// ; …), saut de ligne, puis blancs, tirets de liste, puces ou guillemets.
final RegExp _debutDePhrase =
    RegExp(r'(?:^|[.!?:;…\n])[ \t  ]*(?:[-–—•*>«"(][ \t  ]*)*$', unicode: true);

/// Abréviation juste avant un mot (« M. Dupont », « Dr. Martin », « J. ») :
/// la majuscule qui suit est celle d'un nom propre, pas d'un début de phrase.
/// Sans cette règle, « M. Dupont est venu. » passait pour un texte en casse
/// de phrase (mesure P2-138 : tests existants « M. J. est venu », « M.
/// Bénéficiaire du RSA »).
final RegExp _apresAbreviation = RegExp(
    r'(?:^|[^\p{L}])(?:m|mme|mlle|mr|dr|pr|me|st|ste|\p{L})\.[ \t\u00A0\u202F]*$',
    unicode: true,
    caseSensitive: false);

/// Élision collée à une capitale (« l'EHPAD », « d'IME », « qu'Hôpital ») :
/// la capitale qui suit est celle du mot, pas celle d'un nom propre dont
/// l'apostrophe ferait partie (P2-333). Sans cette lecture, « l'EHPAD »
/// (minuscule + capitales) passait pour un nom propre, le texte basculait en
/// casse ordinaire et un nom écrit en minuscules restait en clair, sans
/// avertissement (P2-332 : 100 % des noms pour `l'`, `d'`, `qu'`, `jusqu'`).
/// Seules ces quatre élisions sont lues, et seulement devant une capitale :
/// « 1' » (confusion d'OCR) reste un chiffre (P2-331 n'est pas faite), et
/// « O'Brien » ou « d'Artagnan » ne sont pas touchés, le préfixe devant être
/// le mot entier avant l'apostrophe. Un mot à initiale capitale derrière
/// l'élision (« l'Hôpital ») reste, hors début de phrase, un nom propre :
/// casse ordinaire, comme sans élision.
final RegExp _elision = RegExp(r"^(?:l|d|qu|jusqu)['’](?=\p{Lu})",
    unicode: true, caseSensitive: false);

/// Jeton : suite de lettres, de chiffres et de barres obliques (« 12/O3/1950 »,
/// « lO/03/1950 »). La barre oblique tient la date entière.
final RegExp _jeton = RegExp(r'[\p{L}\p{Nd}/]+', unicode: true);
final RegExp _chiffre = RegExp(r'\p{Nd}', unicode: true);
final RegExp _lettre = RegExp(r'\p{L}', unicode: true);
final RegExp _lettreAutreQueOcr = RegExp(r'(?![OoIil])\p{L}', unicode: true);

/// Vrai si [jeton] est un nombre mal lu (OCR) : au moins un chiffre, pas plus
/// de lettres que de chiffres, et ces lettres sont toutes des « O », « I » ou
/// « l », lus pour « 0 » ou « 1 ». Sa casse ne dit alors rien du texte : sans
/// cela, « 12/O3/1950 » le faisait passer pour « à casse ordinaire » et le nom
/// voisin écrit sans capitale partait en clair (P2-885 : 200 sur 200).
///
/// Tout autre jeton à chiffres compte : « J.Martin1 » (appel de note) doit
/// garder le texte en casse ordinaire, sinon l'initiale derrière une étiquette
/// n'est plus cherchée et le nom part en clair (reprise, décision 249). Un
/// jeton derrière une initiale (« J.Oli100 ») compte pour la même raison.
bool _nombreMalLu(String jeton) {
  if (_lettreAutreQueOcr.hasMatch(jeton)) return false;
  final chiffres = _chiffre.allMatches(jeton).length;
  return chiffres > 0 && _lettre.allMatches(jeton).length <= chiffres;
}

final RegExp _initialeEnFin =
    RegExp('\\p{Lu}\\.[ \\t\u00A0\u202F]?\$', unicode: true);

/// Vrai si une initiale (« J. ») précède la position [debut].
bool _suitUneInitiale(String text, int debut) =>
    _initialeEnFin.hasMatch(text.substring(debut < 3 ? 0 : debut - 3, debut));

/// Jours et mois : écrits avec une capitale (« Lundi », « en Mars »), ce ne
/// sont pas des noms propres en français, mais une saisie rapide ou un
/// correcteur les capitalise. Neutres pour le seul calcul de la casse, comme
/// un sigle (P2-335). Sans cela, le texte passait en casse ordinaire et un nom
/// écrit en minuscules restait entièrement en clair, sans avertissement
/// (P2-334 : 120 documents sur 120 pour les jours, 120 sur 120 pour les mois).
/// Coût connu : « Mars » ou « Mai » employé comme prénom ou patronyme isolé,
/// seul mot à capitale du texte, n'est plus lu comme un nom propre par ce
/// calcul ; les détecteurs des textes sans majuscule s'appliquent alors.
const Set<String> _joursEtMois = {
  'lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche', //
  'janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août',
  'septembre', 'octobre', 'novembre', 'décembre',
};

/// Initiale devant un patronyme qui est aussi un jour ou un mois (« J.Avril ») :
/// ce patronyme, neutre pour la casse, ne la maintient pas à lui seul.
final RegExp _initialeDevantJourOuMois = RegExp(
    '\\p{Lu}\\.[ \\t\u00A0\u202F]?'
    '(?:Lundi|Mardi|Mercredi|Jeudi|Vendredi|Samedi|Dimanche|Janvier|Février|'
    'Mars|Avril|Mai|Juin|Juillet|Août|Septembre|Octobre|Novembre|Décembre)'
    r'(?!\p{L})',
    unicode: true);

/// Titres de civilité ou de fonction (« Dr », « Pr », « Mme », « M. ») : même
/// raison que [_joursEtMois]. Neutre **seulement** quand un mot en minuscules
/// le suit (« Dr julien chevrier », « M. julien chevrier ») : devant un mot à
/// capitale (« M. Chevrier »), le nom propre qui suit décide de la casse,
/// comme avant. Les initiales (« M. J. est venu ») ne sont donc pas touchées.
///
/// P2-338 : « Me » (avocat), « Mgr » et « Prof » (« Prof. », point facultatif
/// lu par [_suiteDeTitre]) rejoignent la liste, avec la même condition. « me »
/// est aussi un pronom (« il me dit ») : en minuscules il n'a pas de capitale
/// et ne joue pas sur la casse ; seul « Me » à capitale, suivi d'un mot en
/// minuscules, est neutre (« Me julien chevrier » ; « Me Dupont » reste lu
/// comme un nom propre). Coût connu : un « Me » à capitale hors début de
/// phrase, devant un mot en minuscules et sans être un titre, est lu comme un
/// titre ; le texte reste en casse de phrase, ce qui est le côté prudent (les
/// détecteurs des textes sans majuscule s'appliquent en plus).
const Set<String> _titres = {
  'm', 'mme', 'mlle', 'mr', 'dr', 'pr', //
  'me', 'mgr', 'prof',
};

/// Après un titre : point facultatif, blancs, puis un mot en minuscules.
///
/// Lu par `matchAsPrefix` à la fin du titre, sans ancre `^` (qui, hors mode
/// multiligne, ne vaut qu'au début du texte) : la lecture sur une copie de
/// tout le reste du texte (`text.substring(m.end)`) rendait le coût
/// quadratique en le nombre de titres (P2-451 : « Mme et » répété, 12,5 s à
/// 512 Kio pour `casseDuTexte`, 91 s pour `Ecluse.redact`).
final RegExp _suiteDeTitre =
    RegExp(r'\.?[ \t\u00A0\u202F]+\p{Ll}', unicode: true);

/// Casse de [text].
CasseTexte casseDuTexte(String text) {
  // Ces deux tests lisent tout le texte, nombres mal lus compris.
  if (!_majuscule.hasMatch(text)) return CasseTexte.minuscules;
  if (!_minuscule.hasMatch(text)) return CasseTexte.capitales;
  // Avec « J.Avril », les nombres mal lus comptent toujours : les écarter
  // faisait perdre le nom à `InitialeLibelleDetector`.
  final ecarter = !_initialeDevantJourOuMois.hasMatch(text);
  // Nombres mal lus et mots sont lus dans l'ordre : une seule passe.
  final malLus = _jeton
      .allMatches(text)
      .where((j) =>
          ecarter && _nombreMalLu(j[0]!) && !_suitUneInitiale(text, j.start))
      .iterator;
  var encore = malLus.moveNext();
  for (final m in _mot.allMatches(text)) {
    while (encore && malLus.current.end <= m.start) {
      encore = malLus.moveNext();
    }
    if (encore && malLus.current.start <= m.start) continue;
    var mot = m.group(0)!;
    // Le mot est jugé sans son élision ; `debut` (début de phrase) reste
    // mesuré à l'élision, qui ouvre le mot.
    final elision = _elision.firstMatch(mot);
    if (elision != null) mot = mot.substring(elision.end);
    if (!_majuscule.hasMatch(mot)) continue;
    // Sigle tout en capitales (deux lettres au moins) : neutre.
    if (!_minuscule.hasMatch(mot) &&
        mot.replaceAll(RegExp(r"['’-]"), '').length >= 2) {
      continue;
    }
    // Jour, mois ou titre écrit avec sa capitale : neutre (P2-335). Le mot
    // n'a que son initiale en capitale (le cas « tout en capitales » est un
    // sigle, traité plus haut).
    final bas = mot.toLowerCase();
    if (_joursEtMois.contains(bas)) continue;
    if (_titres.contains(bas) &&
        _suiteDeTitre.matchAsPrefix(text, m.end) != null) {
      continue;
    }
    // Seule l'initiale est en capitale, et le mot ouvre une phrase.
    final reste = mot.substring(1);
    final debut = m.start > 40 ? m.start - 40 : 0;
    final avant = text.substring(debut, m.start);
    if (!_majuscule.hasMatch(reste) &&
        _debutDePhrase.hasMatch(avant) &&
        !_apresAbreviation.hasMatch(avant)) {
      continue;
    }
    return CasseTexte.ordinaire;
  }
  return CasseTexte.minuscules;
}

/// [text] en minuscules, ou `null` si la longueur changerait (les positions
/// ne vaudraient plus pour l'original).
String? enMinuscules(String text) {
  final bas = text.toLowerCase();
  return bas.length == text.length ? bas : null;
}
