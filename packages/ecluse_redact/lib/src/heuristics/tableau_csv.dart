/// Tableau CSV à en-tête (P2-61) : les colonnes « Nom », « Prénom »… de
/// l'en-tête désignent des personnes, quelle que soit la valeur des cellules.
///
/// Fonction pure sur le texte : elle ne réécrit rien, elle renvoie des
/// intervalles du texte d'origine. Un tableau reconnu mais incohérent (ligne qui
/// n'a pas le nombre de colonnes de l'en-tête, guillemet non fermé) est refusé
/// par [TableauAmbiguException] : lire de travers un tableau de noms et rendre
/// « rien à masquer » serait un échec silencieux.
library;

import 'dart:async';

import 'package:ecluse_reference/ecluse_reference.dart'
    show FirstNameFrequencies, normName;

import '../drapeaux.dart';
import 'communes_grandes.dart';
import 'communes_par_departement.dart';
import 'french_first_names.dart';
import 'mot_courant.dart';
import 'noms_communs_sujet.dart';
import 'vocabulaire_courant.dart';

/// Levée quand un tableau à en-tête de noms est ambigu. Le message donne la
/// ligne et le motif, jamais le contenu d'une cellule.
final class TableauAmbiguException implements Exception {
  const TableauAmbiguException(this.ligne, this.motif);

  /// Numéro de la ligne fautive (à partir de 1).
  final int ligne;

  /// Motif du refus.
  final String motif;

  @override
  String toString() => 'TableauAmbiguException : ligne $ligne : $motif ; '
      'envoi refusé (tableau de noms ambigu).';
}

/// Intervalle `[start, end)` d'une cellule de nom dans le texte d'origine.
typedef CelluleNom = ({int start, int end});

/// Séparateurs essayés ; la chaîne `\u001E\u001F` regroupe les deux séparateurs de
/// cellules d'un tableau HTML (P2-63).
const _separateurs = [';', '\t', '|', ',', '\u001E\u001F'];

const _colonnesDeNoms = {
  'nom', 'prenom', 'prenoms', 'nomdenaissance', 'nomdusage', 'nomdefamille',
  'nompatient', 'nomdupatient', 'nomnaissance', 'nomusage', 'nomepouse',
  'lastname', 'firstname', 'surname', 'familyname', 'givenname', 'nomprenom', //
};

/// En-têtes d'un tableau de personnes qui ne disent pas « Nom » (P2-919) :
/// « Patient(e) », « Résident(e) », « Agent », « Salarié(e) », « Nom usuel »,
/// « Bénéficiaire ». Sous eux, un patronyme seul restait en clair (79 à 88 /
/// 100, P2-873). Lues par une passe à part, ajoutée à celle des noms : elle ne
/// change ni le séparateur ni les cellules que celle-ci retient.
const _colonnesDePersonnes = {
  'patient', 'patiente', 'resident', 'residente', 'agent', 'agente', //
  'salarie', 'salariee', 'nomusuel', 'beneficiaire', 'nomagent',
  // P2-1356 : en-têtes d'un export en anglais, forme normalisée (« Full
  // Name », « patient_name »). Liste fermée : « Product Name », « File Name »
  // désignent des choses, et « Name » seul est trop large pour y entrer.
  'fullname', 'patientname', 'residentname', 'clientname', 'customername',
  'employee', 'employeename', 'staffname', 'contactname', 'tenantname',
  'guardianname', 'beneficiaryname', 'legalname', 'maidenname',
};

/// Mots de personne qu'un en-tête soude à « nom » ou « prénom » (P2-1045) :
/// « Nom_Abonné », « nom client », « PrénomUsager », « Patient-Nom », « Nom du
/// client ». La liste
/// est fermée : « Nom_Produit », « Nom_Fichier » ou « Nom_Service » désignent
/// des choses. La forme normalisée efface la soudure (« _ », espace, tiret,
/// majuscule).
const _motsDePersonne = [
  'abonne', 'abonnee', 'client', 'cliente', 'salarie', 'salariee', 'patient', //
  'patiente', 'resident', 'residente', 'usager', 'usagere', 'titulaire',
  'contact', 'adherent', 'adherente', 'eleve', 'employe', 'employee',
  'beneficiaire', 'aidant', 'aidante', 'locataire',
];

/// Ce qui peut lier « nom » au mot de personne, en forme normalisée
/// (P2-1065) : rien, « du », « de l’ », « de la » (« Nom de l’abonné »).
const _liaisons = ['', 'du', 'del', 'dela'];

final Set<String> _colonnesDeNomsSoudes = {
  for (final p in _motsDePersonne)
    for (final l in _liaisons) ...['nom$l$p', if (l.isEmpty) '${p}nom'],
}.difference(_colonnesDeNoms);

final Set<String> _colonnesDePrenomsSoudes = {
  for (final p in _motsDePersonne)
    for (final n in ['prenom', 'prenoms'])
      for (final l in _liaisons) ...['$n$l$p', if (l.isEmpty) '$p$n'],
};

/// En-têtes abrégés d'exports (P2-1296), « NOM_PAT », « PRE_PAT », « PRENPAT »,
/// « PAT_NOM » : listes fermées. Lus à part et sans refus : « CH » en fin
/// d'en-tête est parfois pris pour un établissement avec le nom de la ligne
/// suivante, et le tableau paraîtrait alors ambigu.
const _nomsAbreges = {'nompat', 'patnom'};
const _prenomsAbreges = {'prepat', 'prenpat', 'prenompat', 'patprenom'};

/// Réponses d'une colonne « Patient » ou « Agent » qui n'est pas une liste.
const _reponsesDeCellule = {'oui', 'non', 'ouinon'};

/// Mots d'au moins deux lettres d'une cellule.
final _motDeCellule = RegExp(r'[A-Za-zÀ-ÖØ-öø-ÿ]{2,}');

/// Une cellule faite de mots seuls, sans chiffre ni ponctuation.
final _motsSeuls =
    RegExp(r"^[A-Za-zÀ-ÖØ-öø-ÿ]+(?:[ \u00A0\u202F'’-][A-Za-zÀ-ÖØ-öø-ÿ]+)*$");

/// Colonnes de date de naissance (P2-78), en forme normalisée : « Date de
/// naissance », « Naissance », « Né(e) le », « DDN », « DN », « DOB »…
const _colonnesDeNaissance = {
  'datedenaissance', 'naissance', 'nele', 'neele', 'ddn', 'dn', 'dob',
  'datenaissance', 'datenaiss', 'datenais', 'dateofbirth', 'birthdate', //
  'dtnais', 'dtnaiss', 'dnais', 'dnaiss', // « Dt nais. », « D. naiss. »
};

/// Colonnes de lieu de naissance, seul ou réuni à la date (P2-1896) : la case
/// s'écrit « Besançon, le 13/01/1933 », et la date y est celle de la naissance.
/// Hors de [_colonnesDeNaissance] : la case n'est pas une date entière, et une
/// ville seule ne change pas de traitement.
const _colonnesDeLieuDeNaissance = {
  'lieudenaissance', 'lieunaissance', 'lieuetdatedenaissance', //
  'dateetlieudenaissance', 'lieudatedenaissance', 'datelieudenaissance',
  'lieudatenaissance', 'datelieunaissance',
};

/// Colonnes de téléphone (P2-818), en forme normalisée : « Téléphone », « Tél. »,
/// « Portable », « Mobile », « N° de téléphone »…
const _colonnesDeTelephone = {
  'telephone', 'tel', 'telfixe', 'telportable', 'telephonefixe', 'portable', //
  'telephoneportable', 'mobile', 'numerodetelephone', 'numerotelephone', //
  'ndetelephone', 'nodetelephone', 'teldomicile', 'telephonedomicile', //
  'phone', 'gsm', //
};

/// Colonnes de numéro FINESS (P2-818), en forme normalisée.
const _colonnesDeFiness = {
  'finess', 'numerofiness', 'nofiness', 'nfiness', 'numfiness', 'codefiness', //
  'finessgeographique', 'finessjuridique', 'finessej', 'finessgeo', //
};

/// Libellés de formulaire absents du fichier des noms de l'INSEE (noms
/// attribués au moins 30 fois) : sous un « Nom » qui ouvre la première colonne,
/// ils ne sont pas lus comme des noms (P2-1137). « Ville », « Tél », « Pays »,
/// « Tutrice » ou « Dossier » sont des patronymes : ils restent masqués.
/// « Date », « Service » et « Fax » aussi : un vrai tableau « Nom;X » de ces
/// mots doit rester masqué (P2-1070). Liste fermée, donc incomplète.
const _libellesSansPatronyme = {
  'statut', 'etablissement', 'structure', 'codepostal', 'civilite', //
  'datedenaissance', 'tuteur', 'curateur', 'curatrice', 'mandataire',
  'mandatairejudiciaire', 'referent', 'referente', 'medecintraitant',
  'personnedeconfiance', 'personneaprevenir',
};

final _lettresLatines = RegExp(r"^[A-Za-zÀ-ÿ\s'’().:*/-]+$");

const _sansValeur = {
  'null', 'none', 'nan', 'inconnu', 'inconnue', 'vide', 'na', 'nc', 'nr', //
};

const _accents = {
  'à': 'a', 'â': 'a', 'ä': 'a', 'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e', //
  'î': 'i', 'ï': 'i', 'ô': 'o', 'ö': 'o', 'ù': 'u', 'û': 'u', 'ü': 'u', //
  'ç': 'c', //
};

/// Les lettres `a` à `z` de [s], en minuscules et sans accent.
///
/// Appelée pour chaque cellule lue : compare le code du caractère, sans
/// construire de chaîne ni d'expression par lettre (P2-1770, profil P2-1729).
String _normalise(String s) {
  final bas = s.toLowerCase();
  final sb = StringBuffer();
  for (var i = 0; i < bas.length; i++) {
    var code = bas.codeUnitAt(i);
    // Seul un caractère hors ASCII peut porter un accent.
    if (code > 0x7F) code = (_accents[bas[i]] ?? bas[i]).codeUnitAt(0);
    if (code >= 0x61 && code <= 0x7A) sb.writeCharCode(code);
  }
  return sb.toString();
}

/// Découpe une ligne `[debut, fin)` en cellules, en respectant les guillemets
/// doublés. Renvoie `null` si un guillemet reste ouvert.
///
/// Avec [seulsLitteraux] (P2-969), un guillemet au milieu ou à la fin d'une
/// cellule qui ne s'est pas ouverte par un guillemet (pouce « 24" »), ou seul
/// dans sa cellule (« " » pour idem), est un caractère ordinaire. Une cellule
/// ouverte par un guillemet garde la lecture stricte jusqu'à son séparateur.
List<CelluleNom>? _cellules(String text, int debut, int fin, String sep,
    {bool seulsLitteraux = false}) {
  final cellules = <CelluleNom>[];
  var depart = debut;
  var entre = false;
  var citee = false; // la cellule courante s'est ouverte par un guillemet
  for (var i = debut; i < fin; i++) {
    final c = text[i];
    if (c == '"') {
      if (seulsLitteraux && !entre && !citee) {
        if (!_blancs(text, depart, i) ||
            _seulDansSaCellule(text, i, fin, sep)) {
          continue;
        }
        citee = true;
      }
      entre = !entre;
    } else if (!entre && sep.contains(c)) {
      cellules.add((start: depart, end: i));
      depart = i + 1;
      citee = false;
    }
  }
  if (entre) return null;
  cellules.add((start: depart, end: fin));
  return cellules;
}

const _blanc = ' \t\u00A0\u202F';

bool _blancs(String text, int debut, int fin) {
  for (var i = debut; i < fin; i++) {
    if (!_blanc.contains(text[i])) return false;
  }
  return true;
}

/// Rien que des blancs après le guillemet [i], jusqu'au séparateur ou à la fin
/// de la ligne.
bool _seulDansSaCellule(String text, int i, int fin, String sep) {
  var j = i + 1;
  while (j < fin && !sep.contains(text[j]) && _blanc.contains(text[j])) {
    j++;
  }
  return j == fin || sep.contains(text[j]);
}

/// Cellules d'une ligne de données d'un tableau de [nb] colonnes : la lecture
/// stricte, et, seulement si elle ne donne pas [nb] colonnes, celle où un
/// guillemet seul est ordinaire, retenue seulement si elle en donne [nb]. Tout
/// autre cas garde la lecture stricte, donc le même refus (règle 4).
///
/// [refuse] dit si la lecture stricte refuse la ligne. Sinon elle l'abandonne
/// en silence (tableau ignoré ou arrêté là) : la nouvelle lecture peut alors
/// couper un masquage plus long et rendre un nom voisin lisible. Elle est donc
/// signalée au témoin, et la façade l'unit à la lecture sans elle, comme les
/// colonnes de personnes (P2-919).
List<CelluleNom>? _cellulesDeDonnees(
    String text, int debut, int fin, String sep, int nb,
    {required bool Function(List<CelluleNom>? strictes) refuse}) {
  final strictes =
      _sansVidesEnTrop(text, _cellules(text, debut, fin, sep), sep, nb);
  if (strictes != null && strictes.length == nb) return strictes;
  final souples = _sansVidesEnTrop(
      text, _cellules(text, debut, fin, sep, seulsLitteraux: true), sep, nb);
  if (souples == null || souples.length != nb) return strictes;
  if (refuse(strictes)) return souples;
  if (drapeau(_cleSansPersonnes) == true) return strictes;
  signale<TemoinPersonnes>(_cleTemoinPersonnes, (t) => t.appliquee = true);
  return souples;
}

final _horsVideEnTrop = RegExp(r'''[^ \t\r\n\u00A0\u202F"'-]''');

/// Retire les cellules vides au-delà des [nb] colonnes de l'en-tête : un
/// export termine souvent un rang par un séparateur de trop
/// (« Quorvaux;IDE; », P2-1216). Une cellule en trop qui porte un caractère
/// reste un rang d'une autre largeur. Les tableaux HTML ne changent pas.
List<CelluleNom>? _sansVidesEnTrop(
    String text, List<CelluleNom>? cellules, String sep, int nb) {
  if (cellules == null || sep.contains('\u001F')) return cellules;
  // Une cellule faite de guillemets vides ou d'un tiret est vide aussi (sonde
  // de #1795) : refuser ce rang ferait perdre son nom au dossier.
  bool vide(CelluleNom c) =>
      !text.substring(c.start, c.end).contains(_horsVideEnTrop);
  var n = cellules.length;
  while (n > nb && vide(cellules[n - 1])) {
    n--;
  }
  // « |Quorvaux|IDE| » sous « Nom|Poste » : la bordure de gauche.
  final debut = n > nb && vide(cellules.first) ? 1 : 0;
  return n == cellules.length && debut == 0
      ? cellules
      : cellules.sublist(debut, n);
}

/// Rogne les blancs et les guillemets d'une cellule.
CelluleNom _interieur(String text, CelluleNom c) {
  var s = c.start;
  var e = c.end;
  while (s < e && (text[s] == ' ' || text[s] == '\t')) {
    s++;
  }
  while (e > s && (text[e - 1] == ' ' || text[e - 1] == '\t')) {
    e--;
  }
  if (e - s >= 2 && text[s] == '"' && text[e - 1] == '"') {
    s++;
    e--;
  } else if (e > s && text.substring(s, e).split('"').length == 2) {
    // Un guillemet seul au bord (cellule lue avec [_cellulesDeDonnees]
    // seulement, la lecture stricte en donne un nombre pair) ne fait pas
    // partie de la valeur : « Malvaux" » établit « Malvaux » comme « Malvaux ».
    if (text[s] == '"') {
      s++;
    } else if (text[e - 1] == '"') {
      e--;
    }
  }
  return (start: s, end: e);
}

/// Cellules de noms de tous les tableaux à en-tête de [text].
List<CelluleNom> cellulesDeNoms(String text) =>
    List.of(memoire('cellulesDeNoms', text, () => _cellulesDeNomsLues(text),
        empreinte: (c) => c.join()));

List<CelluleNom> _cellulesDeNomsLues(String text) => [
      // P2-1296 : sous un en-tête coupé en deux lignes entre guillemets.
      for (final (debut, bloc) in _blocsAEnteteCoupe(text))
        for (final c in sansRefusDeRang(() => _lecturesDeNoms(bloc)))
          (start: debut + c.start, end: debut + c.end),
      ..._lecturesDeNoms(text),
    ];

List<CelluleNom> _lecturesDeNoms(String text) => [
      ..._cellulesDeColonnes(text, _colonnesDeNoms.contains,
          filtrerNoms: true, traverseVides: true),
      ..._cellulesDePersonnes(text),
      ..._cellulesSoudees(
          text, _colonnesDeNomsSoudes.union(_colonnesDePrenomsSoudes)),
      ..._cellulesSoudees(text, _nomsAbreges.union(_prenomsAbreges),
          refuseLargeur: false),
      ..._valeursDeFormulaire(text),
      ..._cellulesDeRoles(text),
      ..._cellulesDInitiales(text),
      ..._rolesADeuxPoints(text),
      ..._cellulesSansEntete(text),
      ..._nomsReplies(text),
    ];

/// Une ligne faite d'un nom seul : un à trois mots à majuscule, particules en
/// minuscules admises devant eux.
final _ligneDUnNom = RegExp(
    r"^(?:(?:de|du|des|le|la|van|von)[ \u00A0\u202F]+|[dD]['’])*"
    r"\p{Lu}[\p{L}\p{M}'’-]+"
    r"(?:[ \u00A0\u202F]+\p{Lu}[\p{L}\p{M}'’-]+){0,2}$",
    unicode: true);

/// La ligne sous le nom : un prénom, suivi au besoin du reste de la rangée.
final _prenomPuisRangee = RegExp(
    r"^[ \u00A0\u202F]*(\p{Lu}[\p{L}\p{M}'’-]+)"
    r'(?:[ \u00A0\u202F]*$|[ \t\u00A0\u202F]+[^ \t]*[0-9])',
    unicode: true);

/// Une rangée qui reprend après la cellule repliée : une cellule vide ou un
/// matricule, puis une tabulation.
final _resteDeRangee = RegExp(r'^[ \u00A0\u202F]*(?:[^ \t]*[0-9][^\t]*)?\t');

/// Mots de tête d'un planning, jamais un nom replié.
const _enTetesDePlanning = {'nom', 'prenom', 'matricule', 'agent', 'service'};

/// P2-1543 : dans un PDF de tableau, une cellule « Nom Prénom » repliée s'écrit
/// « Nom⏎Prénom⏎reste de la rangée ». Le nom de famille, seul sur sa ligne,
/// n'était reconnu qu'en tête de texte.
///
/// Trois preuves : un nom seul sur sa ligne, un prénom connu sur la suivante,
/// et la rangée qui reprend (matricule ou cellule vide devant une tabulation).
/// Hors d'un tableau, la troisième manque et rien ne change.
List<CelluleNom> _nomsReplies(String text) {
  if (!text.contains('\t')) return const [];
  final lignes = _lignes(text);
  String lue(CelluleNom l) => text.substring(l.start, l.end);
  final sortie = <CelluleNom>[];
  for (var i = 0; i + 1 < lignes.length; i++) {
    // Bornes avant toute expression : le coût reste linéaire.
    if (lignes[i].end - lignes[i].start > 60) continue;
    final brute = lue(lignes[i]);
    final nom = brute.trim();
    if (!_ligneDUnNom.hasMatch(nom)) continue;
    final plat = _normalise(nom);
    if (_enTetesDePlanning.contains(plat) || _moisEtJours.contains(plat)) {
      continue;
    }
    final dessous = lue(lignes[i + 1]).replaceAll('\r', '');
    final prenom = _prenomPuisRangee.firstMatch(dessous);
    if (prenom == null || !_estUnPrenomDeCellule(prenom.group(1)!)) continue;
    final rangee = dessous.contains('\t') ||
        (i + 2 < lignes.length && _resteDeRangee.hasMatch(lue(lignes[i + 2])));
    if (!rangee) continue;
    final debut = lignes[i].start + brute.indexOf(nom);
    sortie.add((start: debut, end: debut + nom.length));
  }
  return sortie;
}

/// Tableaux dont une cellule d'en-tête, entre guillemets, passe à la ligne
/// (« "Nom du⏎patient" », P2-1296) : lus ligne à ligne, ni l'en-tête ni ses
/// colonnes n'étaient reconnus. Chaque bloc va jusqu'à la ligne vide suivante,
/// les fins de ligne de l'en-tête remplacées par des blancs : les positions
/// restent celles de [text], à `debut` près. Lecture **ajoutée** aux autres.
///
/// L'en-tête tient en trois lignes au plus, sa première ligne laisse un
/// guillemet ouvert en tête de cellule, et il porte une colonne de noms connue :
/// des cellules de données coupées ne forment pas de bloc. Les blocs ne se
/// chevauchent pas et ne sont pas redécoupés : le coût reste linéaire.
List<(int, String)> _blocsAEnteteCoupe(String text) {
  if (!text.contains('"')) return const [];
  final lignes = _lignes(text);
  int guillemets(CelluleNom l) =>
      '"'.allMatches(text.substring(l.start, l.end)).length;
  final sortie = <(int, String)>[];
  for (var i = 0; i < lignes.length; i++) {
    final premiere = text.substring(lignes[i].start, lignes[i].end);
    if (!_ouvreUneCellule.hasMatch(premiere) || guillemets(lignes[i]).isEven) {
      continue;
    }
    var total = guillemets(lignes[i]);
    var j = i;
    while (total.isOdd && j + 1 < lignes.length && j - i < 2) {
      total += guillemets(lignes[++j]);
    }
    if (total.isOdd) continue;
    final debut = lignes[i].start;
    final entete =
        text.substring(debut, lignes[j].start).replaceAll(_finDeLigne, ' ');
    if (!_porteUneColonneDeNoms(
        '$entete${text.substring(lignes[j].start, lignes[j].end)}')) {
      continue;
    }
    var k = j;
    while (k + 1 < lignes.length && lignes[k + 1].end > lignes[k + 1].start) {
      k++;
    }
    if (k == j) continue;
    sortie.add(
        (debut, '$entete${text.substring(lignes[j].start, lignes[k].end)}'));
    i = k;
  }
  return sortie;
}

bool _porteUneColonneDeNoms(String ligne) => _separateursSeuls.any(
      (sep) =>
          _cellules(ligne, 0, ligne.length, sep)?.any((c) {
            final n = _normalise(ligne.substring(c.start, c.end));
            return _estLibelleDePersonne(n) ||
                _nomsAbreges.contains(n) ||
                _prenomsAbreges.contains(n);
          }) ??
          false,
    );

/// Un guillemet en tête de cellule, resté ouvert jusqu'à la fin de la ligne.
final _ouvreUneCellule = RegExp('(?:^|[;\t|,])[ \u00A0\u202F]*"[^"]*\\r?\$');
final _finDeLigne = RegExp(r'[\r\n]');

/// Colonnes de rôle ([_libellesDeRole], P2-1093) des tableaux à en-tête qui ont
/// aussi une colonne de noms (« Nom;Tuteur;Ville »). Sans elle, « Tuteur » en
/// première ligne ouvre un formulaire, dont les libellés seraient pris pour des
/// noms. Lecture **ajoutée**, sous le témoin des en-têtes soudés ; elle n'ajoute
/// aucun refus. Avec [pourApprendre], voir [_nomsDeRole].
List<CelluleNom> _cellulesDeRoles(String text, {bool pourApprendre = false}) {
  if (drapeau(_cleSansSoudees) == true || drapeau(_cleSansPersonnes) == true) {
    return const [];
  }
  List<CelluleNom> lit(Set<String> colonnes) {
    try {
      // Elle avale le refus : en lever un de plus (P2-1158) perdrait les rôles
      // des autres tableaux du document.
      return _cellulesDeColonnes(
        text,
        colonnes.contains,
        filtrerNoms: true,
        refuseLargeur: false,
        refuseEntete: (ligne, sep) =>
            _phraseAVirgules(ligne, sep) ||
            !ligne.split(RegExp('[$sep]')).map(_normalise).any(
                  (n) =>
                      _estLibelleDePersonne(n) &&
                      !_colonnesDePrenoms.contains(n),
                ),
      );
    } on TableauAmbiguException {
      return const [];
    }
  }

  // Les colonnes de proches sont lues à part : leurs réponses ordinaires ne
  // sont écartées que chez elles (P2-1104).
  final sortie = [
    for (final colonnes in const [
      _libellesDeRole,
      _libellesDeProche,
      _libellesDeSuite,
    ])
      for (final c in lit(colonnes))
        if (!_reponsesDAttente.contains(
          _normalise(text.substring(c.start, c.end)),
        ))
          ..._nomsDeRole(text, c,
              pourApprendre: pourApprendre,
              proche: !identical(colonnes, _libellesDeRole),
              suite: identical(colonnes, _libellesDeSuite)),
  ];
  if (sortie.isNotEmpty) {
    signale<TemoinPersonnes>(_cleTemoinSoudees, (t) => t.appliquee = true);
  }
  return sortie;
}

/// Colonnes qui portent un intervenant d'un dossier, en plus des libellés de
/// rôle, de proche et de suite (P2-1399). Liste fermée.
const _colonnesDIntervenants = {
  'juriste', 'avocat', 'avocate', 'collaborateur', 'collaboratrice', //
  'gestionnaire', 'instructeur', 'instructrice', 'conseiller', 'conseillere',
  'assistant', 'assistante', 'magistrat', 'notaire', 'expert', 'experte',
  'chargededossier', 'chargeededossier', 'chargedaffaires',
  'chargeedaffaires', 'chargedaffaire', 'chargeedaffaire', 'suivipar',
};

/// « P. Nom », « J.-P. Nom », « M. de Nom » : la cellule entière.
final _initialePuisNom = RegExp(
    r'^\p{Lu}\.(?:-?\p{Lu}\.)?[ \u00A0\u202F]*'
    r"(?:(?:de|du|des|le|la|van|von)[ \u00A0\u202F]+|[dD]['’])*"
    r"\p{Lu}[\p{L}\p{M}'’-]+"
    r"(?:[ \u00A0\u202F]+\p{Lu}[\p{L}\p{M}'’-]+){0,2}$",
    unicode: true);

/// P2-1399 : « Dossier | Juriste » n'a pas de colonne « Nom », et « P. Nom »
/// partait en clair sous un en-tête de rôle. La colonne de rôle est lue sans
/// cette condition, mais **seulement** pour une cellule faite d'une initiale
/// pointée et d'un nom : un service, un état ou un métier n'a pas cette forme.
/// Lecture **ajoutée**, sans refus, sous le témoin des en-têtes soudés.
List<CelluleNom> _cellulesDInitiales(String text) {
  if (drapeau(_cleSansSoudees) == true || drapeau(_cleSansPersonnes) == true) {
    return const [];
  }
  if (!text.contains('.')) return const [];
  final List<CelluleNom> cellules;
  try {
    cellules = _cellulesDeColonnes(
      text,
      (n) =>
          _colonnesDIntervenants.contains(n) ||
          _libellesDeRole.contains(n) ||
          _libellesDeProche.contains(n) ||
          _libellesDeSuite.contains(n),
      filtrerNoms: false,
      refuseLargeur: false,
      refuseEntete: _phraseAVirgules,
    );
  } on TableauAmbiguException {
    return const [];
  }
  final sortie = [
    for (final c in cellules)
      if (_initialePuisNom.hasMatch(text.substring(c.start, c.end))) c,
  ];
  if (sortie.isNotEmpty) {
    signale<TemoinPersonnes>(_cleTemoinSoudees, (t) => t.appliquee = true);
  }
  return sortie;
}

/// P2-1720 : « Occupant » et « Qui » désignent la personne d'une chambre ou
/// d'un lit, et le nom seul y partait en clair (mesure P2-1703).
const _colonnesDOccupant = {'occupant', 'occupante', 'occupants'};

/// « Qui » seul est aussi la colonne d'un plan d'actions (« Action | Qui ») : il
/// n'est lu que si le tableau a une colonne de chambre ou de lit.
const _colonnesDeQui = {'qui'};
const _colonnesDeCouchage = {
  'chambre', 'lit', 'ch', 'nchambre', 'nochambre', 'nodechambre', //
  'ndechambre', 'numchambre', 'numerodechambre', 'nlit', 'nolit', 'numlit',
};

/// Un nom seul : un mot à majuscule, particules admises devant lui.
final _nomSeul = RegExp(
    r"^(?:(?:de|du|des|le|la|van|von|De|Du|Le|La)[ \u00A0\u202F]+|[dD]['’])*"
    r"\p{Lu}[\p{L}\p{M}'’-]+$",
    unicode: true);

/// Ce qu'une case d'occupant porte à la place d'un nom. Forme normalisée ;
/// liste fermée, en plus du vocabulaire courant et des communes. Le
/// coût d'un oubli est un mot masqué à tort, jamais un nom lisible ; le coût
/// d'un mot de trop est un patronyme homonyme laissé en clair, comme avant.
const _jamaisOccupant = {
  // États d'une chambre ou d'un lit.
  'libre', 'occupe', 'occupee', 'vacant', 'vacante', 'vide', 'ferme', 'fermee',
  'reserve', 'reservee', 'disponible', 'indisponible', 'entretien', 'menage',
  'travaux', 'desinfection', 'isolement', 'rangement', 'stock', 'attente',
  'entree', 'sortie', 'admission', 'retour', 'permission', 'visite', 'prevu',
  'annule', 'urgence', 'urgences', 'provisoire', 'double', 'individuel',
  'nouveau', 'nouvelle', 'personne', 'aucun', 'aucune', 'hospitalise',
  'hospitalisee', 'ras', 'nc', 'neant',
  // Qui, sans être une personne nommée.
  'famille', 'equipe', 'tous', 'cadre', 'direction', 'infirmier', 'infirmiere',
  'medecin', 'kine', 'stagiaire', 'invite', 'hote', 'benevole',
  // Objets, lieux et services.
  'fauteuil', 'deambulateur', 'matelas', 'potence', 'verticalisateur',
  'oxygene', 'bureau', 'salon', 'refectoire', 'lingerie', 'pharmacie',
  'foyer', 'residence', 'clinique', 'hopital', 'ehpad', 'geriatrie',
  'psychiatrie', 'cardiologie', 'pneumologie', 'chirurgie',
  'medecine', 'reeducation',
  // Sigles du soin.
  'ide', 'as', 'ash', 'amp', 'aes', 'hdj', 'ssr', 'usld', 'uhr', 'pasa', 'had',
  'ssiad', 'cmp', 'chu', 'vsl', 'bmr', 'covid',
  // Jours, mois, moments.
  'lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche',
  'janvier', 'fevrier', 'mars', 'avril', 'mai', 'juin', 'juillet', 'aout',
  'septembre', 'octobre', 'novembre', 'decembre', 'matin', 'soir', 'midi',
  'nuit',
  // Étiquettes.
  'nom', 'prenom', 'chambre', 'lit', 'etage', 'service', 'unite', 'date',
  'observation', 'regime', 'mobilite', 'statut', 'remarque', 'total',
  'commentaire', 'transmission', 'secteur', 'aile', 'numero', 'occupant',
  'occupante', 'qui',
};

/// Vrai si la case [valeur] d'une colonne d'occupant désigne une personne.
bool _occupantPossible(String valeur) {
  if (!_initialePuisNom.hasMatch(valeur) && !_nomSeul.hasMatch(valeur)) {
    return false;
  }
  // L'initiale et les particules ne disent rien : le dernier mot décide.
  final mot = valeur.split(RegExp(r'[ .\u00A0\u202F]+')).last;
  // Cinq capitales au plus : un sigle de service (« UCC », « MDPH ») avant
  // d'être un nom. Un patronyme aussi court écrit en capitales reste en clair.
  if (mot.length <= 5 && mot == mot.toUpperCase()) return false;
  final plat = _normalise(mot);
  return !_jamaisOccupant.contains(plat) &&
      !vocabulaireCourant.contains(plat) &&
      !motsDeDocument.contains(plat) &&
      !_toutesLesCommunes.contains(_cleDeCommune(mot));
}

/// Toutes les communes, et non les seules grandes : une case « Ornans » ne doit
/// pas devenir un nom. Construit à la première case d'occupant lue.
final Set<String> _toutesLesCommunes = {
  for (final bloc in communesParDepartement.values) ...bloc.split('\n'),
};

/// La forme du référentiel des communes : sans accent, en capitales, sans
/// ponctuation, « ST » lu « SAINT ».
String _cleDeCommune(String mot) => mot
    .toLowerCase()
    .split('')
    .map((c) => _accents[c] ?? c)
    .join()
    .toUpperCase()
    .replaceAll(RegExp('[^A-Z0-9]+'), ' ')
    .trim()
    .replaceAll(RegExp(r'\bST\b'), 'SAINT');

/// P2-1720 : les noms seuls et « J. Nom » des colonnes d'occupant. Lecture
/// **à part**, sans refus, et que le détecteur de noms pose à confiance 0,5 :
/// elle masque la case et n'apprend rien au dossier.
List<CelluleNom> cellulesDOccupants(String text) {
  final List<CelluleNom> cellules;
  try {
    cellules = _cellulesDeColonnes(
      text,
      (n) => _colonnesDOccupant.contains(n) || _colonnesDeQui.contains(n),
      filtrerNoms: false,
      refuseLargeur: false,
      refuseEntete: (ligne, sep) {
        if (_phraseAVirgules(ligne, sep)) return true;
        final titres = ligne.split(RegExp('[$sep]')).map(_normalise).toSet();
        return !titres.any(_colonnesDOccupant.contains) &&
            !titres.any(_colonnesDeCouchage.contains);
      },
    );
  } on TableauAmbiguException {
    return const [];
  }
  return [
    for (final c in cellules)
      if (_occupantPossible(text.substring(c.start, c.end))) c,
  ];
}

/// Cellules des colonnes [colonnes] d'en-têtes soudés (P2-1045). Lues par une
/// passe à part, sous leur propre témoin : la façade unit la lecture d'avant
/// P2-1045, colonnes de [_colonnesDePersonnes] comprises, et celle-ci. Sous le
/// témoin commun, la lecture d'avant n'était plus calculée et un nom voisin
/// repartait en clair (décision 286).
List<CelluleNom> _cellulesSoudees(String text, Set<String> colonnes,
    {bool refuseLargeur = true}) {
  if (drapeau(_cleSansSoudees) == true || drapeau(_cleSansPersonnes) == true) {
    return const [];
  }
  final cellules = _cellulesDeColonnes(
    text,
    colonnes.contains,
    filtrerNoms: true,
    refuseLargeur: refuseLargeur,
    // « nom_client, prenom_client » est un en-tête, pas une phrase.
    refuseEntete: (ligne, sep) =>
        !ligne.contains('_') && _phraseAVirgules(ligne, sep),
  );
  if (cellules.isNotEmpty) {
    signale<TemoinPersonnes>(_cleTemoinSoudees, (t) => t.appliquee = true);
  }
  return cellules;
}

/// Abréviations et réponses qu'une colonne en capitales porte sans nommer
/// personne (planning, contrats). Ni comptées, ni masquées.
const _codesDeCellule = {
  'oui', 'non', 'ok', 'ras', 'nc', 'na', 'rh', 'ca', 'rtt', 'cp', 'cdi', //
  'cdd', 'ide', 'ash', 'as', 'aes', 'amp', 'asg', 'ads', 'cds',
};

final _separateursSeuls = [
  for (final s in _separateurs)
    if (s.length == 1) s,
];

/// Cellules d'un patronyme dans un tableau qu'aucun en-tête ne décrit
/// (P2-1295) : « QUORVAUX;Sophie » sous « NOM_PAT;PRE_PAT » ou sans en-tête.
/// Le prénom était masqué, le patronyme restait une fois sur deux, et la sortie
/// paraissait traitée.
///
/// La preuve est la forme : au moins trois lignes de même largeur, une colonne
/// faite de prénoms et, à côté, une colonne en capitales. Quand la preuve n'est
/// qu'à moitié là, l'envoi est refusé (règle 4). Sont hors de portée un
/// patronyme en minuscules et une colonne de noms éloignée de celle des prénoms.
///
/// Lecture **ajoutée**, sous le témoin des colonnes de personnes : la façade
/// l'unit à la lecture sans elle.
List<CelluleNom> _cellulesSansEntete(String text) {
  if (drapeau(_cleSansPersonnes) == true) return const [];
  final lignes = <CelluleNom>[];
  var debut = 0;
  for (final ligne in text.split('\n')) {
    final fin = debut + ligne.length;
    lignes.add((start: debut, end: ligne.endsWith('\r') ? fin - 1 : fin));
    debut = fin + 1;
  }
  final sortie = <CelluleNom>[];
  for (final sep in _separateursSeuls) {
    var bloc = <List<CelluleNom>>[];
    var premiere = 0;
    void ferme() {
      if (bloc.length >= 3) {
        sortie.addAll(_patronymesDuBloc(text, bloc, premiere));
      }
      bloc = [];
    }

    for (var i = 0; i < lignes.length; i++) {
      final l = lignes[i];
      final cellules = text.substring(l.start, l.end).contains(sep) &&
              !_phraseAVirgules(text.substring(l.start, l.end), sep)
          ? _cellules(text, l.start, l.end, sep, seulsLitteraux: true)
          : null;
      if (cellules == null ||
          (bloc.isNotEmpty && cellules.length != bloc.first.length)) {
        ferme();
      }
      if (cellules == null) continue;
      if (bloc.isEmpty) premiere = i;
      bloc.add([for (final c in cellules) _interieur(text, c)]);
    }
    ferme();
  }
  if (sortie.isNotEmpty) {
    signale<TemoinPersonnes>(_cleTemoinPersonnes, (t) => t.appliquee = true);
  }
  return sortie;
}

/// Mois et jours que l'INSEE connaît aussi comme prénoms : une colonne
/// « Janvier, Avril » n'est pas une colonne de personnes.
const _moisEtJours = {
  'janvier', 'fevrier', 'mars', 'avril', 'mai', 'juin', 'juillet', 'aout', //
  'septembre', 'octobre', 'novembre', 'decembre', 'lundi', 'mardi', //
  'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche',
};

final _prenomsInsee = FirstNameFrequencies.integre();

/// La liste écrite à la main ignore « Solène » ou « Inès » : le fichier des
/// prénoms de l'INSEE complète, au seuil de la détection en prose.
bool _estUnPrenomDeCellule(String valeur) {
  bool connu(String mot) =>
      !_moisEtJours.contains(_normalise(mot)) &&
      (frenchFirstNames.contains(mot.toLowerCase()) ||
          _prenomsInsee.effectif(normName(mot)) >=
              FirstNameFrequencies.seuilIntegre);
  return connu(valeur) || valeur.split('-').every(connu);
}

/// Une valeur de planning, d'état, de service, de couleur ou de lieu : elle peut
/// aussi être un patronyme (« PETIT », « BLANC »), d'où un jugement par colonne.
bool _valeurOrdinaire(String valeur) =>
    valeur.split(RegExp("[ '’-]+")).where((mot) => mot.length > 2).every((mot) {
      final n = _normalise(mot);
      return !RegExp('[aeiouy]').hasMatch(n) ||
          _siglesDeColonne.contains(n) ||
          vocabulaireCourant.contains(n) ||
          vocabulaireCourant.contains(n.replaceFirst(RegExp(r's$'), '')) ||
          _moisEtJours.contains(n) ||
          _valeursDeColonne.contains(n) ||
          communesGrandes.contains(n.toUpperCase());
    });

const _siglesDeColonne = {
  'aipd', 'dpo', 'dsi', 'drh', 'rgpd', 'rdc', 'usld', 'ehpad', 'ssr', 'had', //
  'samu', 'smur', 'mas', 'fam', 'esat', 'ime', 'sessad', 'uhr', 'pasa', //
  'dose', 'cadres', 'aucun', 'aucune', 'total', 'acquis', 'net', //
  'faire', 'sante', 'adjoint', 'adjointe', 'directrice', 'directeur', //
  'salle', 'bleue', 'pontarlier', 'vesoul', 'belfort', 'dole', 'lure', //
  'montbeliard', 'colmar', 'epinal', 'nancy', 'metz', 'macon', 'chalon', //
};

const _valeursDeColonne = {
  'matin', 'matinee', 'midi', 'soir', 'nuit', 'jour', 'garde', 'astreinte', //
  'repos', 'conge', 'conges', 'maladie', 'present', 'presente', 'absent', //
  'absente', 'excuse', 'excusee', 'retard', 'formation', 'reunion', 'fait', //
  'faite', 'cours', 'valide', 'validee', 'refus', 'refuse', 'accord',
  'actif', //
  'active', 'inactif', 'inactive', 'titulaire', 'vacant', 'vacante', 'temps', //
  'plein', 'partiel', 'merci', 'bonjour', 'urgent', 'urgence', 'urgences', //
  'normal', 'moyen', 'bon', 'bien', 'faible', 'fort', 'haut', 'bas',
  'gauche', //
  'droite', 'rouge', 'bleu', 'vert', 'verte', 'jaune', 'noir', 'noire', //
  'blanc', 'blanche', 'gris', 'grise', 'rose', 'violet', 'orange', 'marron', //
  'brun', 'beige', 'cadre', 'agent', 'aide', 'chef', 'interne', 'externe', //
  'medecin', 'infirmier', 'infirmiere', 'stagiaire', 'apprenti', 'cuisine', //
  'accueil', 'lingerie', 'menage', 'entretien', 'jardin', 'atelier',
  'bureau', //
  'direction', 'compta', 'comptabilite', 'commercial', 'technique', 'vente', //
  'homme', 'femme', 'masculin', 'feminin', 'nord', 'sud', 'est', 'ouest', //
  'gynecologie', 'maternite', 'pediatrie', 'chirurgie', 'geriatrie', //
};

/// Lettres seules, mots joints par un blanc, un trait ou une apostrophe.
bool _estAlphabetique(String valeur) =>
    valeur.length >= 2 && _motsSeuls.hasMatch(valeur);

final _deuxLettresSansChiffre =
    RegExp(r'^[^0-9]*\p{L}[^0-9]*\p{L}[^0-9]*$', unicode: true);

/// Les cellules de patronymes d'un bloc de lignes de même largeur dont la
/// première est la ligne [premiere] du texte.
List<CelluleNom> _patronymesDuBloc(
    String text, List<List<CelluleNom>> bloc, int premiere) {
  String valeur(int l, int c) =>
      text.substring(bloc[l][c].start, bloc[l][c].end);
  final largeur = bloc.first.length;
  final sortie = <CelluleNom>[];
  // « Nom;Prénom;UF » : l'en-tête connu dit déjà où sont les noms.
  for (var c = 0; c < largeur; c++) {
    if (_estLibelleDePersonne(_normalise(valeur(0, c)))) return sortie;
  }
  final prises = <int>{};
  for (var p = 0; p < largeur; p++) {
    for (final n in [p - 1, p + 1]) {
      if (n < 0 || n >= largeur || prises.contains(n)) continue;
      // La première ligne est un en-tête quand elle ne porte pas de prénom et
      // nomme la colonne ; un en-tête connu décide à la place de la forme.
      var depart = 0;
      if (!_estUnPrenomDeCellule(valeur(0, p))) {
        final titre = _normalise(valeur(0, n));
        if (_estLibelleDePersonne(titre) ||
            _estUnEntete(valeur(0, n)) ||
            _colonnesDeNaissance.contains(titre)) {
          continue;
        }
        if (titre.contains('nom') || titre.contains('name')) depart = 1;
      }
      var prenoms = 0;
      var remplies = 0;
      final distincts = <String>{};
      var capitales = 0;
      final valeurs = <String>{};
      var ordinaires = 0;
      var comptees = 0;
      final candidates = <CelluleNom>[];
      for (var l = depart; l < bloc.length; l++) {
        final a = valeur(l, p);
        if (a.isNotEmpty) {
          remplies++;
          if (_estUnPrenomDeCellule(a)) {
            prenoms++;
            distincts.add(a.toLowerCase());
          }
        }
        final b = valeur(l, n);
        if (b.isEmpty || _codesDeCellule.contains(_normalise(b))) continue;
        // Seconde ligne d'un en-tête (« patient » sous « Nom du »).
        if (l < 2 && _estLibelle(_normalise(b))) continue;
        comptees++;
        if (!_estAlphabetique(b)) {
          // « MOREL/PETIT », « LOUŸS » : masquées si la colonne l'est.
          if (_deuxLettresSansChiffre.hasMatch(b)) candidates.add(bloc[l][n]);
          continue;
        }
        candidates.add(bloc[l][n]);
        if (b.length >= 3 && b == b.toUpperCase()) {
          capitales++;
          valeurs.add(b);
          if (_valeurOrdinaire(b)) ordinaires++;
        }
      }
      // Deux prénoms différents et deux capitales au moins : « Rose » répétée
      // ou une cellule seule ne font pas un tableau de personnes.
      if (distincts.length < 2 || valeurs.length < 2) continue;
      // « Sophie;MATIN », « Karim;ABSENT », « Julie;CARDIOLOGIE » : la moitié
      // de mots ordinaires suffit, ce n'est pas une colonne de patronymes.
      if (2 * ordinaires >= capitales) continue;
      if (2 * prenoms < remplies || 2 * capitales < comptees) continue;
      if (5 * prenoms < 4 * remplies || 5 * capitales < 4 * comptees) {
        if (drapeau(_cleSansRefusDeLaFacade) == true) continue;
        throw TableauAmbiguException(
          premiere + 1,
          'colonne de prénoms à côté d\'une colonne en capitales sans en-tête '
          'reconnu',
        );
      }
      prises.add(n);
      sortie.addAll(candidates);
      // Un seul patronyme par prénom.
      break;
    }
  }
  return sortie;
}

/// Cellules des colonnes [_colonnesDePersonnes] qui peuvent désigner quelqu'un.
List<CelluleNom> _cellulesDePersonnes(String text,
    {bool refuseLargeur = true}) {
  if (drapeau(_cleSansPersonnes) == true) return const [];
  final cellules = [
    for (final c in _cellulesDeColonnes(
      text,
      _colonnesDePersonnes.contains,
      filtrerNoms: true,
      refuseLargeur: refuseLargeur,
      refuseEntete: _phraseAVirgules,
    ))
      if (_peutEtreUnePersonne(text.substring(c.start, c.end))) c,
  ];
  if (cellules.isNotEmpty) {
    signale<TemoinPersonnes>(_cleTemoinPersonnes, (t) => t.appliquee = true);
  }
  return cellules;
}

/// Pour la façade : relire sans les refus de largeur (P2-1158).
T sansRefusDeRang<T>(T Function() corps) =>
    runZoned(corps, zoneValues: {_cleSansRefusDeLaFacade: true});

final Object _cleSansRefusDeLaFacade = Object();

final Object _cleSansPersonnes = Object();
final Object _cleTemoinPersonnes = Object();
final Object _cleSansSoudees = Object();
final Object _cleTemoinSoudees = Object();
final Object _cleSansReprise = Object();
final Object _cleTemoinReprise = Object();

final Object _cleSansSecondEntete = Object();
final Object _cleTemoinSecondEntete = Object();

/// Témoin : mis à vrai quand une cellule de [_colonnesDePersonnes] a été lue,
/// ou quand un guillemet seul a fait lire une ligne que la lecture stricte
/// abandonnait en silence (P2-969), en-tête compris (P2-984).
class TemoinPersonnes {
  bool appliquee = false;
}

/// Exécute [corps] avec un témoin des colonnes de personnes.
Future<T> avecTemoinPersonnes<T>(
        TemoinPersonnes t, Future<T> Function() corps) =>
    runZoned(corps, zoneValues: {_cleTemoinPersonnes: t});

/// Exécute [corps] avec un témoin des en-têtes soudés (P2-1045).
Future<T> avecTemoinSoudees<T>(TemoinPersonnes t, Future<T> Function() corps) =>
    runZoned(corps, zoneValues: {_cleTemoinSoudees: t});

/// Exécute [corps] avec un témoin des reprises après une ligne vide (P2-1749).
Future<T> avecTemoinReprise<T>(TemoinPersonnes t, Future<T> Function() corps) =>
    runZoned(corps, zoneValues: {_cleTemoinReprise: t});

/// Exécute [corps] sans reprendre un tableau après une ligne vide (lecture
/// d'avant P2-1749). Une cellule lue après elle réserve son texte, et le
/// détecteur de noms n'apprenait plus le patronyme qu'elle contient : la façade
/// unit les deux lectures, qui ne peuvent alors qu'ajouter.
T sansReprise<T>(T Function() corps) =>
    runZoned(corps, zoneValues: {_cleSansReprise: true});

/// Exécute [corps] avec un témoin des seconds en-têtes (P2-1805).
Future<T> avecTemoinSecondEntete<T>(
        TemoinPersonnes t, Future<T> Function() corps) =>
    runZoned(corps, zoneValues: {_cleTemoinSecondEntete: t});

/// Exécute [corps] sans relire les seconds en-têtes (lecture d'avant P2-1805).
/// Une cellule lue sous eux réserve son texte, et le détecteur de noms
/// n'apprenait plus le patronyme qu'elle contient : la façade unit les deux
/// lectures, qui ne peuvent alors qu'ajouter.
Future<T> sansSecondEntete<T>(Future<T> Function() corps) =>
    runZoned(corps, zoneValues: {_cleSansSecondEntete: true});

/// Exécute [corps] sans lire les en-têtes soudés (lecture d'avant P2-1045).
Future<T> sansColonnesSoudees<T>(Future<T> Function() corps) =>
    runZoned(corps, zoneValues: {_cleSansSoudees: true});

/// Exécute [corps] sans lire les colonnes de personnes (lecture d'avant
/// P2-919), ni les lignes que seuls [_cellulesDeDonnees] (P2-969) ou
/// [_cellulesDEntete] (P2-984) font lire sans refus antérieur. Une cellule nouvellement lue découpait un empan qui débordait sur
/// la cellule voisine, et ce débordement redevenait lisible : la façade unit
/// les deux lectures, qui ne peuvent alors qu'ajouter.
Future<T> sansColonnesDePersonnes<T>(Future<T> Function() corps) =>
    runZoned(corps, zoneValues: {_cleSansPersonnes: true});

/// « Patient, calme ce matin » ou « Patient ; suivi en cours » ouvrent une
/// phrase, pas un tableau : une virgule suivie d'un blanc et d'une minuscule,
/// ou un point-virgule entouré de blancs (typographie française) suivi d'une
/// minuscule. Sans ce tri, deux phrases de même ponctuation puis une troisième
/// différente faisaient refuser le document.
bool _phraseAVirgules(String ligne, String sep) =>
    (sep == ',' && RegExp(r',\s+[a-zà-öø-ÿ]').hasMatch(ligne)) ||
    (sep == ';' && RegExp(r'\s;\s+[a-zà-öø-ÿ]').hasMatch(ligne));

/// Une cellule d'une colonne de personnes n'en désigne pas une si elle n'a
/// aucun mot (« 1037 »), si elle répond oui ou non, si ses seuls mots sont
/// ceux de l'en-tête (« Patient 3 »), ou si elle est une locution faite des
/// seuls mots, dont un commence par une minuscule, sans capitales entières ni
/// prénom connu (« Eau de javel », « En attente »). Un chiffre ou une
/// ponctuation (« Allard (né en 1950) ») garde la cellule masquée.
bool _peutEtreUnePersonne(String valeur) {
  if (_reponsesDeCellule.contains(_normalise(valeur))) return false;
  final mots = [
    for (final m in _motDeCellule.allMatches(valeur))
      if (!_repeteUnEnTete(m[0]!)) m[0]!,
  ];
  if (mots.isEmpty) return false;
  if (mots.length == 1) return true;
  if (!_motsSeuls.hasMatch(valeur) || mots.first == mots.first.toUpperCase()) {
    return true;
  }
  final locution = mots.skip(1).any((m) =>
      m[0] != m[0].toUpperCase() && !_particulesDeNom.contains(_normalise(m)));
  return !locution ||
      mots.any((m) =>
          frenchFirstNames.contains(m.toLowerCase()) ||
          frenchFirstNames.contains(_normalise(m)));
}

/// Vrai si [mot] répète un en-tête de personne (« Patient 3 »). « Employée »,
/// en français, se normalise comme l'en-tête anglais « Employee » : accentué,
/// il reste un mot ordinaire de la cellule (P2-1356).
bool _repeteUnEnTete(String mot) {
  final n = _normalise(mot);
  return _colonnesDePersonnes.contains(n) &&
      (n != 'employee' || mot.toLowerCase() == n);
}

/// Colonnes « prénom » : elles désignent une personne mais n'établissent pas de
/// patronyme (P2-845).
const _colonnesDePrenoms = {'prenom', 'prenoms', 'firstname', 'givenname'};

/// Particules écartées d'un nom de famille de plusieurs mots (« Le Gall »,
/// « de la Tour ») : seuls les mots qui les suivent sont retenus (P2-845).
const _particulesDeNom = {
  'de', 'du', 'des', 'la', 'le', 'les', 'van', 'von', 'der', 'den', 'ten', //
  'el', 'al', 'di', 'da', 'dos', 'das', 'd', 'l', //
};

/// Civilités et mentions d'état civil écrites dans une cellule de nom (« Mme
/// Destrac », « Durand née Petit ») : la première les établissait comme
/// patronymes et masquait chaque « née » ou « madame » du document (P2-902).
/// Sans accent. Elles ne sont écartées qu'à côté d'un autre mot qui n'est pas un
/// prénom : « Veuve » seul, comme « Veuve Paul », reste lu comme un nom.
const _marqueursDeCivilite = {
  'nee', 'epouse', 'veuve', 'madame', 'monsieur', 'mme', 'mlle', 'mr', //
};

/// Parmi les précédents, ceux qui ne sont jamais un nom de famille.
const _civilitesAbregees = {'mme', 'mlle', 'mr'};

/// « X dit Y », « X alias Y » : écartés seulement **après** un nom qui n'est pas
/// un prénom ; en tête de cellule, le mot peut être le nom lui-même.
const _marqueursDeSurnom = {'dit', 'dite', 'alias'};

/// Mots de document qui sont aussi des patronymes de l'INSEE (« Bilan »,
/// « Courrier », « Dossier »…) : sous un en-tête « Nom » ils sont masqués dans
/// la cellule, mais n'établissent pas de patronyme, sinon chaque « Le dossier
/// est prêt. » serait masqué (P2-845, 25 % de masquages nouveaux sur 200
/// phrases sans cette liste). Sans accent, minuscules. Liste fermée, écrite
/// d'après la langue, pas tirée d'un corpus de mesure ; le coût est un vrai
/// patronyme identique à l'un d'eux, non rattrapé plus loin (comme sur `main`).
const motsDeDocument = {
  'bilan', 'courrier', 'compte', 'dossier', 'fiche', 'liste', 'plan', //
  'version', 'note', 'notes', 'rapport', 'projet', 'rendu', 'ordonnance', //
  'certificat', 'copie', 'final', 'planning', 'index', 'profil', 'scan', //
};

/// Un mot qui peut être un nom de famille : des lettres, avec tiret ou
/// apostrophe au milieu, au moins deux lettres.
final _motDeNom =
    RegExp(r"^[A-Za-zÀ-ÖØ-öø-ÿ][A-Za-zÀ-ÖØ-öø-ÿ'’-]*[A-Za-zÀ-ÖØ-öø-ÿ]$");

/// Patronymes (minuscules) que les cellules des colonnes de noms de famille des
/// tableaux à en-tête de [text] établissent (P2-845). Une valeur masquée sous un
/// en-tête « Nom » l'est par la lecture d'en-tête, non comme mention certaine :
/// sans ceci, le même nom écrit seul plus loin restait en clair (188 / 200,
/// P2-830). Le tableau est la preuve : la colonne dit que la cellule est un nom
/// de famille.
///
/// Une colonne « Prénom » n'établit rien. Une colonne « Nom Prénom » établit son
/// premier mot (l'ordre est celui de l'en-tête). Une cellule de plusieurs mots
/// établit chaque mot qui n'est pas une particule : sur-masquer est accepté, une
/// fuite non. Les mots écartés par [ecarte] (mots courants, décidés par
/// l'appelant) n'établissent rien. Une civilité ou une mention d'état civil
/// voisine d'un nom n'établit rien non plus (P2-902) ; ces mots sont ajoutés en
/// minuscules à [marqueurs], car l'appelant les garde pour repérer le nom qui
/// les suit (« Nee Quorvel ») sans les masquer eux-mêmes. Ne lève pas : le refus
/// d'un tableau ambigu reste à [cellulesDeNoms].
Set<String> patronymesDeTableau(
  String text, {
  bool Function(String mot)? ecarte,
  Set<String>? marqueurs,
}) {
  // P2-1241 : reprise dans un même appel à `redact`. La présence de [ecarte]
  // est dans la clé : ses deux emplois ne rendent pas la même chose.
  final (noms, marques) =
      memoire('patronymesDeTableau:${ecarte != null}', text, () {
    final m = <String>{};
    return (_patronymesLus(text, ecarte: ecarte, marqueurs: m), m);
  }, empreinte: (r) => '${r.$1.join(',')}|${r.$2.join(',')}');
  marqueurs?.addAll(marques);
  return {...noms};
}

Set<String> _patronymesLus(
  String text, {
  required bool Function(String mot)? ecarte,
  required Set<String> marqueurs,
}) {
  final sortie = <String>{
    for (final (_, bloc) in _blocsAEnteteCoupe(text))
      ...sansRefusDeRang(
          () => _patronymesDirects(bloc, ecarte: ecarte, marqueurs: marqueurs)),
    ..._patronymesDirects(text, ecarte: ecarte, marqueurs: marqueurs),
  };
  return sortie;
}

Set<String> _patronymesDirects(
  String text, {
  required bool Function(String mot)? ecarte,
  required Set<String> marqueurs,
}) {
  final sortie = <String>{};
  void ajoute(String valeur, {required bool premierSeulement}) {
    final mots = valeur.split(RegExp(r'[ \t\u00A0\u202F]+'));
    final noms = mots.where(_motDeNom.hasMatch).toList();
    var avant = false; // un nom précède dans la cellule
    bool estPrenom(String m) =>
        frenchFirstNames.contains(m.toLowerCase()) ||
        frenchFirstNames.contains(_normalise(m));
    final aUnAutreNom = noms.any(
        (m) => !_marqueursDeCivilite.contains(_normalise(m)) && !estPrenom(m));
    for (final mot in noms) {
      final bas = mot.toLowerCase();
      final cle = _normalise(bas);
      if (_particulesDeNom.contains(cle) || motsDeDocument.contains(cle)) {
        continue;
      }
      if ((_civilitesAbregees.contains(cle) && noms.length > 1) ||
          (aUnAutreNom && _marqueursDeCivilite.contains(cle)) ||
          (avant && _marqueursDeSurnom.contains(cle))) {
        marqueurs.add(bas);
        continue;
      }
      if (!estPrenom(mot)) avant = true;
      if (ecarte != null && ecarte(mot)) continue;
      sortie.add(bas);
      if (premierSeulement) return;
    }
  }

  // Lue sur un sous-ensemble de colonnes, une table peut se découper avec un
  // autre séparateur que la lecture des noms et paraître ambiguë : on n'en
  // tire alors rien, sans ajouter de refus. Un tableau de noms réellement
  // ambigu reste refusé par [cellulesDeNoms] dans le détecteur.
  void lit(List<CelluleNom> Function() cellulesLues,
      {required bool premierSeulement}) {
    final List<CelluleNom> cellules;
    try {
      cellules = cellulesLues();
    } on TableauAmbiguException {
      return;
    }
    for (final c in cellules) {
      final valeur = text.substring(c.start, c.end);
      ajoute(valeur, premierSeulement: premierSeulement);
    }
  }

  List<CelluleNom> colonnes(bool Function(String) estColonne) =>
      _cellulesDeColonnes(text, estColonne,
          filtrerNoms: true, refuseLargeur: false);
  lit(
    () => colonnes((n) =>
        _colonnesDeNoms.contains(n) &&
        n != 'nomprenom' &&
        !_colonnesDePrenoms.contains(n)),
    premierSeulement: false,
  );
  lit(() => colonnes((n) => n == 'nomprenom'), premierSeulement: true);
  lit(() => _cellulesDePersonnes(text, refuseLargeur: false),
      premierSeulement: false);
  lit(() => _cellulesSoudees(text, _colonnesDeNomsSoudes, refuseLargeur: false),
      premierSeulement: false);
  lit(() => _cellulesSoudees(text, _nomsAbreges, refuseLargeur: false),
      premierSeulement: false);
  lit(() => _valeursDeFormulaire(text, pourApprendre: true),
      premierSeulement: false);
  lit(() => _cellulesDeRoles(text, pourApprendre: true),
      premierSeulement: false);
  lit(() => _cellulesDInitiales(text), premierSeulement: false);
  lit(() => _rolesADeuxPoints(text, pourApprendre: true),
      premierSeulement: false);
  return sortie;
}

/// Colonnes d'identifiant de compte (P2-1033), en forme normalisée : les
/// libellés de P2-1013 mis en en-tête (« Matricule », « ID client »,
/// « customer_id »…). « username » reste exclu, comme dans la prose.
const _personnesDeCompte = [
  'client', 'cliente', 'salarie', 'salariee', 'utilisateur', 'utilisatrice', //
  'employe', 'employee', 'agent', 'agente', 'usager', 'usagere',
];
final _colonnesDIdentifiants = <String>{
  'matricule', 'identifiant', 'identifiantinterne', 'identifiantdeconnexion', //
  'customerid', 'clientid', 'employeeid', 'userid', 'user',
  for (final p in _personnesDeCompte) ...[
    'id$p',
    'matricule$p',
    'identifiant$p',
  ],
  // P2-1754 : les colonnes d'un export de logiciel de soin. « N° », « no »,
  // « num » ou « numéro », avec ou sans « de » : liste fermée.
  'ipp', 'iep',
  for (final n in const ['n', 'no', 'num', 'numero']) ...[
    '${n}ipp',
    '${n}iep',
    for (final d in const ['', 'd', 'de']) ...[
      '$n${d}allocataire',
      '$n${d}contrat',
      '$n${d}salarie',
      '$n${d}salariee',
    ],
  ],
};

/// P2-1804 (mesure P2-1789) : d'autres intitulés qui désignent une personne.
/// Liste fermée ; « Référence », « Dossier », « Contrat », « Séjour », « Id »,
/// « Agent » et « Adhérent » seuls n'y sont pas.
///
/// P2-1815 : les mêmes avec l'article (« ID du patient », « N° de la
/// mutuelle ») et ceux que suit « n° » (« Badge n° »).
final _colonnesDePersonne = <String>{
  for (final p in const ['patient', 'patiente', 'resident', 'residente'])
    for (final a in _articles) ...[
      'id$a$p',
      'identifiant$a$p',
      'code$a$p',
    ],
  for (final p in _personnesDeCompte)
    for (final a in _articles) 'code$a$p',
  for (final n in const ['n', 'no', 'num', 'numero']) ...[
    for (final a in _articles) ...[
      for (final p in const ['usager', 'resident', 'residente', 'client'])
        '$n$a$p',
      for (final o in const ['nda', 'ins', 'secu', 'mutuelle', 'caf', 'mdph'])
        '$n$a$o',
      '$n${a}sej',
    ],
    for (final c in _colonnesSuiviesDeNumero) '$c$n',
  ],
  for (final a in _articles) 'ipp${a}patient',
  'nip',
  'nda',
  // P2-1878 (mesure P2-1845) : intitulés abrégés ou collés d'exports.
  'dossierno', 'ippnumber', 'patnum', 'numpat', 'refsalarie',
  'nsej',
  'nosej',
  'ins',
  ..._colonnesDeBadge,
};

/// P2-1877 (mesure P2-1845) : intitulés d'exports anglais ou collés, en forme
/// normalisée (« patient_id » et « PatientID » s'y confondent). Liste fermée ;
/// la valeur est filtrée comme sous « Badge » : une date ou un lot rangés là
/// restent lisibles.
const _colonnesDExport = {
  'patientid', 'residentid', 'residentno', 'employeeno', 'employeenumber', //
  'empid', 'staffid', 'mrn', 'badgeid',
};

/// « de », « d' », « du », « de la », « de l' », en forme normalisée.
const _articles = ['', 'd', 'de', 'du', 'dela', 'del'];

/// Les personnes soignées ou accompagnées, pour « IPP du … » et « N° de dossier
/// du … » (P2-1844).
const _personnesSoignees = [
  'patient', 'patiente', 'resident', 'residente', 'enfant', //
];

/// P2-1844 : « ID de l'agent », « Identifiant du salarié », « IPP de la
/// résidente », « Matricule n° », « RPPS n° ».
///
/// Lus **à part** des ensembles d'origine, jamais avec eux : une ligne de
/// formulaire « ID de l'agent;481516 » au-dessus d'un tableau serait sinon
/// prise pour son en-tête, et le vrai en-tête ne serait plus lu.
final _colonnesDePersonne2 = <String>{
  for (final a in _articles) ...[
    for (final p in const [..._personnesDeCompte, 'enfant']) ...[
      'id$a$p',
      'identifiant$a$p',
    ],
    for (final p in _personnesSoignees) 'ipp$a$p',
  ],
  for (final n in const ['n', 'no', 'num', 'numero']) ...[
    'matricule$n',
    'rpps$n',
  ],
};

/// « Badge d'accès n° » et « N° de dossier du patient », où une date ou un lot
/// reste lisible comme sous « Badge ».
final _colonnesDeBadge2 = <String>{
  for (final n in const ['n', 'no', 'num', 'numero']) ...[
    'badgedacces$n',
    for (final a in _articles)
      for (final p in _personnesSoignees) ...[
        '${n}dossier$a$p',
        '${n}dedossier$a$p',
      ],
  ],
};

/// Les intitulés courts que « n° » peut suivre.
const _colonnesSuiviesDeNumero = ['badge', 'mat', 'ins', 'nip', 'nda'];

/// « Badge » et « Mat. », suivis ou non de « n° ».
final _colonnesDeBadge = <String>{
  for (final c in const ['badge', 'mat']) ...[
    c,
    for (final n in const ['n', 'no', 'num', 'numero']) '$c$n',
  ],
};

/// Sous ces intitulés, trois chiffres de suite : « 7h-14h » sous « Mat. » ou
/// « 2 » sous « Badge » ne sont pas un numéro.
///
/// P2-1844 : ou trois paires à un même séparateur (« 48 15 16 », « 48.15.16 »).
final _troisChiffres = RegExp(
    r'[0-9]{3}|(?<![0-9])[0-9]{2}([ .\u00A0\u202F])[0-9]{2}\1[0-9]{2}(?![0-9])');

/// P2-1815 : sous « Badge » et « Mat. », une date, un horaire ou « lot 250 »
/// ne sont pas un numéro. Cette règle DÉMASQUE : la case entière doit avoir
/// l'une de ces formes, « lot » ne porte que trois chiffres et l'année est en
/// 20xx : une date de 19xx rangée là est une naissance (sonde de #2505).
final _dateHoraireOuLot = RegExp(
  r'^(?:(?:0?[1-9]|[12][0-9]|3[01])([/.-])(?:0?[1-9]|1[0-2])\1(?:20)[0-9]{2}'
  r'|20[0-9]{2}-(?:0[1-9]|1[0-2])-(?:0[1-9]|[12][0-9]|3[01])'
  '|$_heure(?:\\s*[-–]\\s*$_heure)?'
  r'|lot\s+[0-9]{1,3})$',
  caseSensitive: false,
);

const _heure = r'(?:[01]?[0-9]|2[0-3])\s*[h:]\s*(?:[0-5][0-9])?';

/// Colonnes dont la valeur est un identifiant même sans chiffre.
const _colonnesDeConnexion = {'login', 'nomutilisateur', 'nomdutilisateur'};

/// Valeurs d'une colonne de connexion qui disent un état, pas un identifiant.
const _etatsDeConnexion = {
  'oui', 'non', 'actif', 'inactif', 'impossible', 'oublie', 'bloque', //
};

final _unChiffre = RegExp('[0-9]');

/// Cellules des colonnes d'identifiant des tableaux à en-tête de [text]
/// (P2-1033) : le libellé est l'en-tête de la colonne. Comme en prose
/// (P2-1013), la valeur porte un chiffre, sauf sous « Login » et « Nom
/// d'utilisateur ». Ne lève pas : un tableau de noms ambigu reste refusé par
/// [cellulesDeNoms], et ces colonnes n'ajoutent aucun refus.
List<CelluleNom> cellulesDIdentifiants(String text) {
  List<CelluleNom> lit(Set<String> colonnes) {
    try {
      return _cellulesDeColonnes(
        text,
        colonnes.contains,
        filtrerNoms: false,
        refuseEntete: _phraseAVirgules,
        traverseVides: true,
      );
    } on TableauAmbiguException {
      return const [];
    }
  }

  final sortie = [
    for (final c in lit(_colonnesDIdentifiants))
      if (_unChiffre.hasMatch(text.substring(c.start, c.end))) c,
    for (final c in lit(_colonnesDePersonne
        .difference(_colonnesDeBadge)
        .difference(_colonnesDIdentifiants)))
      if (_troisChiffres.hasMatch(text.substring(c.start, c.end))) c,
    for (final c in lit(_colonnesDeBadge.union(_colonnesDExport)))
      if (_troisChiffres.hasMatch(text.substring(c.start, c.end)) &&
          !_dateHoraireOuLot.hasMatch(text.substring(c.start, c.end).trim()))
        c,
    for (final c in lit(_colonnesDeConnexion))
      if (!_etatsDeConnexion
              .contains(_normalise(text.substring(c.start, c.end))) &&
          !_sansValeur.contains(_normalise(text.substring(c.start, c.end))) &&
          _normalise(text.substring(c.start, c.end)).isNotEmpty)
        c,
  ];
  // P2-1844 : en plus des lectures ci-dessus, sans redonner une case déjà lue.
  final lues = {for (final c in sortie) c.start};
  for (final c in [
    ...lit(_colonnesDePersonne2),
    for (final c in lit(_colonnesDeBadge2))
      if (!_dateHoraireOuLot.hasMatch(text.substring(c.start, c.end).trim())) c,
  ]) {
    if (_troisChiffres.hasMatch(text.substring(c.start, c.end)) &&
        lues.add(c.start)) {
      sortie.add(c);
    }
  }
  return sortie..sort((a, b) => a.start.compareTo(b.start));
}

/// En-têtes d'une colonne de numéros RPPS, en forme normalisée (P2-1380) :
/// « RPPS », « N° RPPS », « Numéro RPPS ». Liste fermée.
const _colonnesRpps = {'rpps', 'nrpps', 'norpps', 'numrpps', 'numerorpps'};

/// P2-1844 : « RPPS n° ». Lu à part (voir [_colonnesDePersonne2]).
const _colonnesRppsSuivies = {'rppsn', 'rppsno', 'rppsnum', 'rppsnumero'};

/// Cellules des colonnes « RPPS » des tableaux à en-tête de [text] (P2-1380) :
/// l'en-tête est le libellé qui, en prose, fait masquer un numéro à clé
/// fausse. Ne lève pas, comme [cellulesDIdentifiants].
List<CelluleNom> cellulesDeRpps(String text) {
  List<CelluleNom> lit(Set<String> colonnes) {
    try {
      return _cellulesDeColonnes(
        text,
        colonnes.contains,
        filtrerNoms: false,
        refuseEntete: _phraseAVirgules,
      );
    } on TableauAmbiguException {
      return const [];
    }
  }

  final sortie = [...lit(_colonnesRpps)];
  final lues = {for (final c in sortie) c.start};
  for (final c in lit(_colonnesRppsSuivies)) {
    if (lues.add(c.start)) sortie.add(c);
  }
  return sortie..sort((a, b) => a.start.compareTo(b.start));
}

/// En-têtes d'une colonne de NIR, en forme normalisée (P2-1539). Liste fermée :
/// les libellés qui, en prose, font masquer un NIR sans sa clé.
const _colonnesNir = {
  'nir', 'securitesociale', 'nss', 'noss', 'numss', 'numeross', //
  'nsecuritesociale', 'nosecuritesociale', 'numerosecuritesociale',
  'ndesecuritesociale', 'numerodesecuritesociale',
  'nassure', 'ndassure', 'numeroassure', 'numerodassure',
};

/// Cellules des colonnes de NIR des tableaux à en-tête de [text] (P2-1539). Ne
/// lève pas, comme [cellulesDeRpps].
List<CelluleNom> cellulesDeNir(String text) {
  try {
    return _cellulesDeColonnes(
      text,
      _colonnesNir.contains,
      filtrerNoms: false,
      refuseEntete: _phraseAVirgules,
    );
  } on TableauAmbiguException {
    return const [];
  }
}

/// Cellules des colonnes de date de naissance de tous les tableaux à en-tête de
/// [text] (P2-78) : le contexte de naissance est l'en-tête de la colonne.
List<CelluleNom> cellulesDeNaissance(String text) => _cellulesDeColonnes(
      text,
      _colonnesDeNaissance.contains,
      filtrerNoms: false,
    );

/// Cellules des colonnes de lieu de naissance (P2-1896).
List<CelluleNom> cellulesDeLieuDeNaissance(String text) => _cellulesDeColonnes(
      text,
      _colonnesDeLieuDeNaissance.contains,
      filtrerNoms: false,
    );

/// En-tête « Date de naissance » coupé sur deux lignes (P2-1391) : ce qu'il
/// reste dans la cellule de la première, et ce que porte la suivante.
const _entetesDeNaissanceCoupes = {
  'datede': 'naissance',
  'date': 'denaissance'
};

/// Cellules des colonnes dont l'en-tête « Date de naissance » passe à la ligne
/// (P2-1391). Une liste en PDF dont la colonne est étroite donne « Date de »
/// en cellule de l'en-tête, « naissance » seul à la ligne suivante, puis les
/// autres intitulés : aucune de ces lignes n'est un en-tête au sens de
/// [_entete], et toutes les dates restaient en clair.
///
/// La preuve est double : « Date de » (ou « Date ») occupe une cellule entière,
/// et la ligne suivante porte une cellule entière « naissance » (ou « de
/// naissance »). Une colonne « Date » nue ne dit rien. Toutes les cellules de
/// ce rang sont rendues jusqu'à la ligne vide ou à la première ligne sans le
/// séparateur ; l'appelant ne garde que celles qui sont une date entière. Un
/// bloc lu n'est pas relu : le coût reste linéaire.
List<CelluleNom> cellulesDeNaissanceAEnteteCoupe(String text) {
  final lignes = _lignes(text);
  final sortie = <CelluleNom>[];
  List<String> mots(CelluleNom l, String sep) => [
        for (final c
            in _cellules(text, l.start, l.end, sep, seulsLitteraux: true) ??
                const <CelluleNom>[])
          _normalise(text.substring(c.start, c.end)),
      ];
  var i = 0;
  while (i + 1 < lignes.length) {
    final tete = lignes[i];
    var suite = i + 1;
    for (final sep in const [';', '\t', '|', ',']) {
      if (tete.end - tete.start > 400 ||
          !text.substring(tete.start, tete.end).contains(sep)) {
        continue;
      }
      final titres = mots(tete, sep);
      final rang = titres.indexWhere(_entetesDeNaissanceCoupes.containsKey);
      if (rang < 0) continue;
      final dessous = lignes[i + 1];
      if (dessous.end - dessous.start > 400 ||
          !mots(dessous, sep)
              .contains(_entetesDeNaissanceCoupes[titres[rang]])) {
        continue;
      }
      var j = i + 2;
      for (; j < lignes.length; j++) {
        final l = lignes[j];
        if (l.start == l.end) break;
        final cellules =
            _cellules(text, l.start, l.end, sep, seulsLitteraux: true);
        if (cellules == null || cellules.length < 2) break;
        if (cellules.length > rang) {
          final c = _interieur(text, cellules[rang]);
          if (c.end > c.start) sortie.add(c);
        }
      }
      suite = j;
      break;
    }
    i = suite;
  }
  return sortie;
}

/// Cellules des colonnes de téléphone des tableaux à en-tête de [text]
/// (P2-818) : le contexte est l'en-tête de la colonne.
List<CelluleNom> cellulesDeTelephone(String text) => _cellulesDeColonnes(
      text,
      _colonnesDeTelephone.contains,
      filtrerNoms: false,
    );

/// Cellules des colonnes FINESS des tableaux à en-tête de [text] (P2-818).
List<CelluleNom> cellulesDeFiness(String text) => _cellulesDeColonnes(
      text,
      _colonnesDeFiness.contains,
      filtrerNoms: false,
    );

/// Libellés qu'un formulaire à deux colonnes porte à gauche, en plus des
/// en-têtes de personne (P2-1065). Liste fermée.
const _libellesDeFormulaire = {
  'ville', 'commune', 'adresse', 'codepostal', 'cp', 'pays', 'email', //
  'courriel', 'mail', 'fax', 'statut', 'date', 'service', 'unite', 'chambre',
  'fonction', 'societe', 'organisme', 'civilite', 'sexe', 'age', 'motif',
  'objet', 'reference', 'dossier', 'numero', 'commentaire', 'observation',
  // P2-1118 : sans lui, un formulaire était lu comme un tableau.
  'etablissement',
};

/// Libellés de rôle d'un formulaire dont la valeur désigne une personne
/// (P2-1093). Liste fermée, « Employeur » excepté. Ils ne sont pas dans
/// [_estLibelle] : la lecture stricte ne les connaît pas, seule la lecture qui
/// ajoute ([_formulairePartiel], donc formulaire prouvé) les lit.
const _libellesDeRole = {
  'tuteur', 'tutrice', 'curateur', 'curatrice', 'mandataire', //
  'mandatairejudiciaire', 'medecintraitant', 'referent', 'referente',
  'infirmierreferent', 'infirmierereferente', 'personnedeconfiance',
  'personneaprevenir', 'conjoint', 'conjointe', 'pere', 'mere',
};

/// Autres libellés et colonnes de personnes (P2-1104) : proches, contacts et
/// auteurs. Mêmes conditions que [_libellesDeRole]. Liste fermée.
const _libellesDeProche = {
  'representantlegal', 'representantelegale', 'tuteurlegal', 'contact', //
  'personnecontact', 'contactdurgence', 'aidant', 'aidante', 'aidantprincipal',
  'procheaidant', 'assistantsocial', 'assistantesociale',
  'medecincoordonnateur', 'accompagnant', 'accompagnante', 'visiteur',
  'visiteuse', 'interlocuteur', 'interlocutrice', 'signataire', 'redacteur',
  'redactrice',
};

/// Services, métiers et moyens de contact qui répondent sous un libellé de
/// [_libellesDeProche] (« Contact ; Accueil ») : jamais lus sous eux. Ailleurs
/// rien ne change. Liste fermée, donc incomplète : un autre mot à majuscule y
/// est lu comme un nom.
const _reponsesDeProche = {
  'accueil', 'technique', 'secretariat', 'direction', 'astreinte', //
  'standard', 'infirmerie', 'sante', 'pompiers', 'samu', 'gendarmerie',
  'police', 'commissariat', 'ambulance', 'ambulancier', 'taxi', 'sur', 'place',
  'bureau', 'entrees', 'transport', 'sanitaire', 'pharmacie', 'benevole',
  'benevoles', 'voisinage', 'voisins', 'proches', 'lingerie', 'animation',
  'animateur', 'animatrice', 'restauration', 'cuisine', 'entretien', 'interim',
  'stagiaire', 'remplacant', 'remplacante', 'comptabilite', 'administration',
  'urgence', 'urgences', 'permanence', 'coordination', 'gouvernante',
  'auxiliaire', 'vie', 'portage', 'repas', 'unite', 'courriel', 'mail',
  'portable', 'fax', 'sms', 'ssiad', 'saad', 'had', 'ccas', 'apa', 'mdph',
  'cpam', 'msa', 'caf', 'mutuelle', 'prefecture',
  'poste', 'plombier', 'electricien', 'ascensoriste', 'chauffagiste',
  'livreur', 'fournisseur', 'prestataire', 'facteur', 'coiffeur', 'coiffeuse',
};

/// Suite de [_libellesDeProche] (P2-1113) : famille, soignants et démarches.
/// Liste fermée. « Destinataire » et « Expéditeur » n'y sont pas : leur valeur
/// est d'ordinaire un service ou un organisme. « sur » est « Sœur » une fois
/// normalisé : le « œ » n'a pas de décomposition.
const _libellesDeSuite = {
  'redigepar', 'signepar', 'demandeur', 'demandeuse', 'responsable', //
  'responsablelegal', 'responsablelegale', 'chauffeur', 'chauffeuse',
  'accompagnateur', 'accompagnatrice', 'medecin', 'psychologue',
  'kinesitherapeute', 'kine', 'infirmier', 'infirmiere',
  'aidesoignant', 'aidesoignante', 'educateur', 'educatrice',
  'educateurreferent', 'educatricereferente', 'famille', 'proche', 'enfant',
  'fils', 'fille', 'frere', 'soeur', 'sur', 'epoux', 'epouse', 'titulaire',
  'coordinateur', 'coordinatrice', 'intervenant', 'intervenante', 'mandant',
  'heritier', 'heritiere',
};

/// Réponses ordinaires propres à [_libellesDeSuite] (« Fille ; Aînée »,
/// « Demandeur ; Lui-même »), en plus de [_reponsesDeProche]. À part pour ne
/// rien retirer aux libellés déjà lus. Liste fermée, donc incomplète. Les mots
/// qui sont aussi des patronymes courants (« Cousin », « Voisin », « Parent »,
/// « Cadet », « Légal ») n'y entrent pas : ils restent masqués.
const _reponsesDeSuite = {
  'nombreuse', 'nombreux', 'mariee', 'antalgiques', 'doliprane', //
  'luimeme', 'ellememe', 'coordonnateur', 'coordonnatrice', 'traitant', //
  'suppleant', 'suppleante', 'informe', 'informee', 'contacte', 'contactee',
  'eloigne', 'eloignee', 'occupe', 'occupee', 'indisponible', 'injoignable',
  'aine', 'ainee', 'cadette', 'unique', 'majeur', 'majeure', 'mineur',
  'mineure', 'aidant', 'aidante', 'liberal', 'liberale', 'specialise',
  'specialisee', 'interne', 'externe', 'exterieur', 'exterieure', 'vacataire',
  'contractuel', 'contractuelle', 'intervenant', 'intervenante',
  'accord',
  'adjoint',
  'administratif',
  'adopte',
  'adoptee',
  'adoptive',
  'agite',
  'agitee',
  'allergique',
  'anesthesiste',
  'apresmidi',
  'arttherapeute',
  'assure',
  'assuree',
  'aumonier',
  'autonome',
  'ayant',
  'bilan',
  'binome',
  'blanchisserie',
  'bloc',
  'caisse',
  'calme',
  'cardiologie',
  'chef',
  'cheffe',
  'chirurgien',
  'clinicien',
  'clinicienne',
  'collectif',
  'compte',
  'conducteur',
  'confie',
  'confiee',
  'conflit',
  'coordinateur',
  'coordinatrice',
  'coreferent',
  'croixrouge',
  'daccord',
  'daccueil',
  'dastreinte',
  'delegation',
  'demifrere',
  'demisur',
  'dependant',
  'dependante',
  'dermatologue',
  'descolarise',
  'diplome',
  'diplomee',
  'domicilie',
  'domiciliee',
  'educatif',
  'endormi',
  'endormie',
  'enseignant',
  'enseignante',
  'epuise',
  'epuisee',
  'etage',
  'etudiant',
  'etudiante',
  'externat',
  'favorable',
  'fin',
  'fonctionnaire',
  'geriatrie',
  'gestion',
  'handicape',
  'handicapee',
  'hebergeant',
  'hebergeante',
  'hygiene',
  'hygieniste',
  'identique',
  'impossibilite',
  'indirect',
  'inquiet',
  'inquiete',
  'institutionnalise',
  'institutionnalisee',
  'interesse',
  'interessee',
  'interimaire',
  'internat',
  'interprete',
  'lassociation',
  'lassure',
  'lemployeur',
  'letablissement',
  'logistique',
  'lusager',
  'maintenance',
  'minibus',
  'mitemps',
  'mobilisation',
  'moniteur',
  'moniteureducateur',
  'monitrice',
  'monoparentale',
  'musicotherapeute',
  'nephrologue',
  'neuropsychologue',
  'nourrisson',
  'nouveaune',
  'occasionnel',
  'ophtalmologue',
  'oppose',
  'opposee',
  'organisme',
  'partenaire',
  'passera',
  'pedicure',
  'permis',
  'personnel',
  'plateforme',
  'pneumologue',
  'pool',
  'praticien',
  'premature',
  'prescripteur',
  'presomptif',
  'procuration',
  'protection',
  'psychiatrie',
  'psychomotricien',
  'psychomotricienne',
  'puericultrice',
  'qualite',
  'radiologie',
  'radiologue',
  'recherche',
  'recomposee',
  'reeducation',
  'renoncant',
  'reseau',
  'reservataire',
  'residant',
  'responsable',
  'ressources',
  'rez',
  'rhumatologue',
  'rupture',
  'scolaire',
  'scolarise',
  'scolarisee',
  'services',
  'socioestheticienne',
  'soins',
  'soussigne',
  'soutenante',
  'specialiste',
  'sportif',
  'succession',
  'technicien',
  'technicienne',
  'temps',
  'testamentaire',
  'titulaire',
  'transmissions',
  'transporteur',
  'universel',
  'urgentiste',
  'usager',
  'vaccine',
  'vaccinee',
  'vehicule',
  'veilleur',
  'visites',
  'volante',
  'weekend', //
  // Une colonne « Famille » d’un tableau de médicaments dit une classe.
  'neuroleptique',
  'antipsychotique',
  'antalgique',
  'anxiolytique',
  'antidepresseur',
  'hypnotique',
  'antibiotique',
  'anticoagulant',
  'antiepileptique',
  'antihypertenseur',
  'diuretique',
  'laxatif',
  'benzodiazepine',
  'thymoregulateur', //
};

/// Titres écartés devant le nom d'une valeur de rôle : « Dr » appris comme un
/// patronyme masquerait chaque « Dr » du document.
const _titresDevantUnNom = {
  'm', 'mr', 'mme', 'mlle', 'monsieur', 'madame', 'dr', 'docteur', 'pr', //
  'professeur', 'me', 'maitre',
};

/// Mots qui répondent sous un libellé de rôle sans nommer personne : jamais lus. Liste fermée ; un
/// patronyme fréquent (« Marie », « Voisin », « Neveu », « Maison ») n'y entre
/// pas.
const _motsSansNom = {
  'oui', 'non', 'aucun', 'aucune', 'inconnu', 'inconnue', 'neant', 'pas', //
  'de', 'du', 'des', 'la', 'le', 'les', 'un', 'une', 'sa', 'son', 'ses', 'en',
  'a', 'au', 'aux', 'chez', 'domicile', 'tel', 'telephone',
  'sans', 'voir', 'idem', 'attente', 'cours', 'dossier', 'definir', 'nommer',
  'designer', 'designe', 'designee', 'decede', 'decedee', 'vivant', 'vivante',
  'retraite', 'retraitee', 'mariee', 'celibataire', 'veuf', 'veuve', 'divorce',
  'divorcee', 'separe', 'separee', 'pacse', 'pacsee', 'famille', 'fille',
  'fils', 'frere', 'soeur', 'epoux', 'epouse', 'compagnon', 'compagne',
  'concubin', 'concubine', 'conjoint', 'conjointe', 'mere', 'pere', 'enfant',
  'enfants', 'parents', 'niece', 'voisine', 'amie',
  'tutelle', 'curatelle', //
};

/// Un organisme n'est pas une personne : la valeur n'est lue que jusqu'à lui
/// (« UDAF du Doubs » masquerait chaque « Doubs » du dossier).
const _motsDOrganisme = {
  'udaf', 'atmp', 'mjpm', 'association', 'service', 'ehpad', 'chu', 'chs', //
  'mairie', 'societe', 'entreprise', 'ets', 'garage', 'cabinet', 'tribunal',
  'hopital', 'clinique', 'foyer', 'residence', 'conseil', 'agence', 'office',
};

/// Métiers, états et réponses qui peuvent ouvrir une valeur de rôle avec leur
/// majuscule (« Tuteur ; Absent », « Référent ; Cardiologue »). Pas lus : le
/// dossier reprend tout nom lu, et le mot disparaîtrait des pièces suivantes.
const _metiersEtEtats = {
  'presence', 'entente', 'divorce', 'divorcee', 'divorces', 'rassurante', //
  'absent', 'absente', 'present', 'presente', 'seul', 'seule', 'social', //
  'sociale', 'juge', 'medecin', 'cardiologue', 'psychiatre', 'psychologue',
  'neurologue', 'geriatre', 'generaliste', 'pediatre', 'dentiste', 'infirmier',
  'infirmiere', 'soignant', 'soignante', 'kine', 'kinesitherapeute',
  'ergotherapeute', 'orthophoniste', 'assistant', 'assistante', 'educateur',
  'educatrice', 'cadre', 'secretaire', 'directeur', 'directrice', 'tuteur',
  'tutrice', 'curateur', 'curatrice', 'mandataire', 'judiciaire', 'referent',
  'referente', 'equipe', 'refus', 'refuse', 'refusee', 'prevenu',
  'prevenue', 'prevenir', 'rappeler', 'hopital', 'clinique', 'foyer',
  'tribunal', 'mairie', 'departement', 'autre', 'autres', 'meme', 'personne',
  'hospitalise', 'hospitalisee', 'malade', 'disponible', 'joignable', 'actif',
  'active', 'vit', 'vacances', 'conge', 'parti', 'partie', 'sorti', 'sortie',
  'conseil', 'departemental', 'departementale', 'regional', 'aide', 'ide',
  'as', 'ash', 'ras', 'rpps', 'finess', 'siret', 'nir', 'iban', 'notaire',
  'avocat', 'avocate', 'pharmacien', 'pharmacienne', 'dieteticien',
  'dieteticienne', 'medicale', 'medical', 'mesure', 'demande', 'signe',
  'signee', 'lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi',
  'dimanche', 'matin', 'soir', 'midi', 'nuit', 'jour', 'jours', 'semaine',
  'passe', 'vient', 'appelle', 'habite', 'souhaite', 'accepte', 'contacter',
};

/// Mots grammaticaux : la valeur d'un libellé de rôle qui en est un n'est pas un
/// nom (P2-1102). **Pas une garde de l'apprentissage** : « Sans », « Celle »,
/// « Deux » sont aussi des patronymes attestés (sonde de #1677).
const _motsGrammaticaux = {
  'actuellement', 'afin', 'ainsi', 'alors', 'apres', 'assez', 'au',
  'aucun', //
  'aucune', 'aussi', 'aussitot', 'autant', 'aux', 'avant', 'avec',
  'beaucoup', //
  'bien', 'bientot', 'car', 'ce', 'celle', 'celles', 'celui', 'cependant', //
  'certaines', 'certains', 'ces', 'cet', 'cette', 'ceux', 'chacun',
  'chacune', //
  'chaque', 'chez', 'cinq', 'combien', 'comme', 'comment', 'contre',
  'dans', //
  'davantage', 'deja', 'demain', 'depuis', 'desormais', 'deux', 'donc',
  'dont', //
  'dorenavant', 'doucement', 'egalement', 'elle', 'elles', 'en', 'encore',
  'enfin', //
  'ensemble', 'ensuite', 'entre', 'envers', 'environ', 'et', 'eux',
  'guere', //
  'hier', 'hors', 'ici', 'il', 'jamais', 'je', 'jusque', 'laquelle', //
  'lentement', 'lequel', 'lesquels', 'leur', 'leurs', 'longtemps', 'lors',
  'lorsque', //
  'maintenant', 'mais', 'malgre', 'me', 'meme', 'memes', 'mes', 'mieux', //
  'moins', 'mon', 'ne', 'neanmoins', 'non', 'nos', 'nous', 'oui', //
  'outre', 'par', 'parce', 'parfois', 'parmi', 'partout', 'pas', 'pendant', //
  'peu', 'plus', 'plusieurs', 'plutot', 'pour', 'pourquoi', 'pourtant',
  'presque', //
  'puis', 'puisque', 'quand', 'quasi', 'quasiment', 'quatre', 'que',
  'quelque', //
  'quelquefois', 'quelques', 'qui', 'quoi', 'quoique', 'rarement', 'rien',
  'sa', //
  'sans', 'sauf', 'se', 'selon', 'ses', 'seule', 'seulement', 'sinon', //
  'sous', 'souvent', 'sur', 'surtout', 'ta', 'tantot', 'tard', 'te', //
  'tellement', 'tot', 'toujours', 'tous', 'tout', 'toute', 'toutes',
  'tres', //
  'trois', 'trop', 'un', 'une', 'uniquement', 'vers', 'vite', 'voici', //
  'voila', 'vos', 'vous', 'vraiment', //
};

/// Ce que la valeur [c] d'un libellé de rôle donne à lire : dans chaque segment
/// (« Quorvaux, sa fille » en a deux), les mots à majuscule qui se suivent, sans
/// titre ni lien de parenté. La suite est une remarque : lue, « Quorvaux, très
/// disponible » masquait « très » dans tout le dossier (sonde de #1679). Un mot
/// par intervalle : une autre lecture qui prend une partie de la cellule
/// (« Docteur Tymea ») évinçait l'intervalle entier, et le nom qui suit restait
/// en clair.
List<CelluleNom> _nomsDeRole(String text, CelluleNom c,
    {required bool pourApprendre,
    required bool proche,
    required bool suite,
    bool courant = false}) {
  bool sansNom(String mot) {
    final n = _normalise(mot);
    return _motsSansNom.contains(n) ||
        _metiersEtEtats.contains(n) ||
        nomsCommunsSujet.contains(n) ||
        _motsGrammaticaux.contains(n) ||
        // P2-1255 : « Référent : Douleur ». Ces mots sont absents des fichiers de
        // l'Insee : les rendre lisibles ne montre aucun nom connu. Lignes
        // « Rôle : valeur » seules : les tableaux gardent leur lecture.
        (courant && vocabulaireCourant.contains(n)) ||
        (proche && _reponsesDeProche.contains(n)) ||
        (suite && _reponsesDeSuite.contains(n));
  }

  bool minuscule(String mot) => mot == mot.toLowerCase();
  final mots = [
    for (final m in _jeton.allMatches(text.substring(c.start, c.end)))
      (start: c.start + m.start, end: c.start + m.end, mot: m[0]!),
  ];
  // Rien ne sépare « a » et « b » qu'un blanc, un point ou un trait.
  bool liees(int k) =>
      k < mots.length &&
      !_finDeSegment.hasMatch(text.substring(mots[k - 1].end, mots[k].start)) &&
      !_liaisonsDeNoms.contains(mots[k].mot.toLowerCase());

  final sortie = <CelluleNom>[];
  var k = 0;
  while (k < mots.length) {
    var titre = false;
    var noms = 0;
    var ouvert = true;
    do {
      final (:start, :end, :mot) = mots[k];
      k++;
      if (!ouvert || !_uneLettre.hasMatch(mot)) {
        // « 39100 Dole » : une adresse, pas un nom.
        if (_codePostalSeul.hasMatch(mot)) ouvert = false;
        continue;
      }
      if (noms == 0 && _titresDevantUnNom.contains(_normalise(mot))) {
        titre = true;
      } else if (_motsDOrganisme.contains(_normalise(mot))) {
        ouvert = false;
      } else if (_particulesDeNom.contains(_normalise(mot)) &&
          liees(k) &&
          !minuscule(mots[k].mot)) {
        // « Le » de « Le Goff » fait partie du nom ; il n'est pas appris.
        if (!pourApprendre && !minuscule(mot)) {
          sortie.add((start: start, end: end));
        }
      } else if (sansNom(mot)) {
        ouvert = noms == 0;
      } else if (!minuscule(mot)) {
        noms++;
        sortie.add((start: start, end: end));
      } else {
        // « Tymea quorvaux », « Dr quorvaux » : une minuscule n'est un nom
        // qu'en fin de segment, et n'est apprise que derrière un titre.
        if (!liees(k) && (noms == 1 || titre) && !(pourApprendre && !titre)) {
          sortie.add((start: start, end: end));
        }
        ouvert = false;
      }
    } while (liees(k));
    if (k < mots.length &&
        _liaisonsDeNoms.contains(mots[k].mot.toLowerCase())) {
      k++;
    }
  }
  return sortie;
}

/// Fin de segment d'une valeur de rôle : « Quorvaux, sa fille (tél. …) ».
final _finDeSegment =
    RegExp(r'[,;:()/&+\n]|[ \u00A0\u202F][-–—][ \u00A0\u202F]');

const _liaisonsDeNoms = {'et', 'ou', 'puis'};

final _codePostalSeul = RegExp(r'^[0-9]{5}$');

/// Mot d'une valeur de rôle, toutes écritures (« Wałęsa ») : un chiffre lu à la
/// place d'une lettre (« V4uquiet ») n'y coupe rien.
final _jeton =
    RegExp(r"[\p{L}\p{M}\p{N}]+(?:['’\-][\p{L}\p{M}\p{N}]+)*", unicode: true);

final _uneLettre = RegExp(r'\p{L}', unicode: true);

/// Réponses d'attente d'un formulaire : ce ne sont pas des noms.
const _reponsesDAttente = {
  'enattente', 'nonrenseigne', 'nonrenseignee', 'apreciser', 'nonprecise', //
  'nonprecisee', 'aconfirmer', 'acompleter', 'neant', 'adefinir', //
  'voirdossier', 'sansobjet', 'aucun', 'aucune', 'encours', 'confidentiel',
  'obligatoire', 'noncommunique', 'noncommuniquee',
};

/// Mots qui, à droite de la première ligne, disent un en-tête de tableau
/// (« Nom;Poste », « Nom;Fonction habituelle ») et non une valeur (P2-1070).
/// S'y ajoutent les libellés de [_estLibelle].
const _entetesDeColonne = {
  'poste', 'lieu', 'fonction', 'note', 'notes', 'role', 'metier', 'grade', //
  'profession', 'equipe', 'site', 'antenne', 'secteur', 'etablissement',
  'entreprise', 'valeur', 'type', 'description', 'colonne', 'champ', 'texte',
  'horaire', 'horaires', 'contrat', 'montant', 'total', 'quantite', 'presence',
  'remarque', 'remarques', 'nombre', 'identifiant', 'id', 'matricule', //
  'regime', 'diagnostic', 'traitement', 'medecin', 'referent', 'echelon',
  'affectation', 'bureau', 'salaire', 'anciennete', 'heure', 'heures', 'jour',
};

bool _estLibelle(String n) =>
    _libellesDeFormulaire.contains(n) ||
    _estLibelleDePersonne(n) ||
    _colonnesDeTelephone.contains(n) ||
    _colonnesDeNaissance.contains(n);

bool _estLibelleDePersonne(String n) =>
    _colonnesDeNoms.contains(n) ||
    _colonnesDePersonnes.contains(n) ||
    _colonnesDeNomsSoudes.contains(n) ||
    _colonnesDePrenomsSoudes.contains(n);

/// Vrai si [ligne] et [suivante] sont deux rangs d'un même tableau : autant de
/// [sep], et la première ne s'arrête pas sur une liaison (« EHPAD Les »).
/// « Quorvaux;EHPAD Les Tilleuls⏎Brelard;… » : l'établissement avalait
/// « Brelard », et tous les noms de la colonne partaient en clair (décision
/// 304). Coût : « Centre hospitalier Louis⏎Pasteur;Dole », coupé dans sa
/// cellule, laisse « Pasteur » en clair.
bool sontDeuxRangs(String ligne, String suivante, String sep) {
  int compte(String l) => sep.allMatches(l).length;
  final n = compte(ligne);
  return n > 0 && n == compte(suivante) && !_finSurLiaison.hasMatch(ligne);
}

final _finSurLiaison = RegExp(
    r"(?:(?<![\wÀ-ÿ])(?:de|du|des|la|le|les|et|sur|en|saint|sainte|st|ste)|[dl]['’])\s*$",
    caseSensitive: false);

/// Vrai si la ligne qui commence à [debut] est une ligne de saisie : un libellé
/// connu, puis [sep] (P2-1118). La lecture d'établissement s'arrête devant
/// elle : « Les Tilleuls⏎Nom;… » avalait le libellé « Nom », et le nom partait
/// en clair. Une suite de nom (« EHPAD Les⏎Tilleuls ») n'en est pas une.
bool ouvreUneLigneDeSaisie(String text, int debut, String sep) {
  var i = debut;
  while (i < text.length && !sep.contains(text[i])) {
    if (text[i] == '\n' || i - debut > 60) return false;
    i++;
  }
  if (i == text.length) return false;
  final n = _normalise(text.substring(debut, i));
  return _estLibelle(n) || _designeQuelquUn(n);
}

bool _designeQuelquUn(String n) =>
    _estLibelleDePersonne(n) ||
    _libellesDeRole.contains(n) ||
    _libellesDeProche.contains(n) ||
    _libellesDeSuite.contains(n);

bool _estUnEntete(String valeur) {
  final n = _normalise(valeur);
  return _estLibelle(n) ||
      _entetesDeColonne.contains(n) ||
      _entetesDeColonne.contains(_normalise(valeur.split(_entreMots).first));
}

final _entreMots = RegExp(r'[ \t\u00A0\u202F]+');

/// Formulaire à deux colonnes ouvert à la ligne [i] (P2-1065) : un bloc d'au
/// moins deux lignes de deux cellules, toutes avec un libellé connu à gauche,
/// dont la première valeur n'est pas un en-tête de colonne (« Nom;Ville »,
/// « Nom;Poste »). Le bloc commence à [i] : sous une ligne qui porte le même
/// séparateur, ce sont les rangs d'un tableau. Rend les lignes (libellé,
/// valeur) et l'index de la ligne suivante, ou `null`.
(List<(String, CelluleNom)>, int)? _formulaire(
    String text, List<CelluleNom> lignes, int i, String sep) {
  bool porte(CelluleNom l) {
    for (var k = l.start; k < l.end; k++) {
      if (sep.contains(text[k])) return true;
    }
    return false;
  }

  if (i > 0 && porte(lignes[i - 1])) return null;
  final rangs = <(String, CelluleNom)>[];
  var j = i;
  for (; j < lignes.length; j++) {
    final l = lignes[j];
    if (l.start == l.end || !porte(l)) break;
    final cells = _cellules(text, l.start, l.end, sep);
    // P2-1272 : le formulaire s'arrête où commence un autre tableau.
    if (cells != null &&
        cells.length != 2 &&
        _ouvreUnAutreTableau(text, lignes, j, sep)) {
      break;
    }
    if (cells == null || cells.length != 2) return null;
    final g = _interieur(text, cells[0]);
    final libelle = _normalise(text.substring(g.start, g.end));
    if (!_estLibelle(libelle) ||
        _phraseAVirgules(text.substring(l.start, l.end), sep)) {
      return null;
    }
    rangs.add((libelle, _interieur(text, cells[1])));
  }
  if (rangs.length < 2) return null;
  final premiere = rangs.first.$2;
  if (_estUnEntete(text.substring(premiere.start, premiere.end))) return null;
  return (rangs, j);
}

/// Formulaire à libellés inconnus ouvert à la ligne [i] (P2-1084) : « Médecin
/// traitant », « Tuteur » ou « Mutuelle » à gauche faisaient relire tout le bloc
/// comme un tableau, et la valeur de « Nom client » restait en clair. La liste
/// des libellés ne sera jamais complète : ici un libellé inconnu est toléré,
/// mais seulement si une ligne prouve le formulaire ([_prouveUnFormulaire]).
/// Chaque ligne du bloc a deux cellules. Ne sert qu'à **ajouter**
/// ([_valeursDeFormulaire]) : la lecture en tableau n'en tient pas compte. Les
/// libellés inconnus sont rendus avec les autres ; leur valeur n'est pas lue.
(List<(String, CelluleNom)>, int)? _formulairePartiel(
    String text, List<CelluleNom> lignes, int i, String sep) {
  bool porte(CelluleNom l) {
    for (var k = l.start; k < l.end; k++) {
      if (sep.contains(text[k])) return true;
    }
    return false;
  }

  // Un bloc se lit depuis sa première ligne : le reprendre à chacune coûterait
  // le carré de sa longueur.
  if (i > 0 && porte(lignes[i - 1])) return null;
  final rangs = <(String, CelluleNom)>[];
  var prouve = false;
  var nom = false;
  var prenom = false;
  var libelleSur = false;
  var j = i;
  for (; j < lignes.length; j++) {
    final l = lignes[j];
    if (l.start == l.end || !porte(l)) break;
    final cells = _cellules(text, l.start, l.end, sep);
    if (cells == null || cells.length != 2) return null;
    final g = _interieur(text, cells[0]);
    final d = _interieur(text, cells[1]);
    final libelle = _normalise(text.substring(g.start, g.end));
    prouve =
        prouve || _prouveUnFormulaire(libelle, text.substring(d.start, d.end));
    // « Nom;X » et « Prénom;Y » sur deux lignes : aucun tableau ne s'écrit
    // ainsi (décision 304).
    nom = nom || libelle == 'nom' || libelle == 'nomdefamille';
    prenom = prenom || _colonnesDePrenoms.contains(libelle);
    // Même preuve avec un libellé qu'aucun patronyme ne porte : « Nom;X » puis
    // « Tuteur;Y » laissait les deux noms en clair (décision 307).
    libelleSur = libelleSur || _libellesSansPatronyme.contains(libelle);
    prouve = prouve || nom && (prenom || libelleSur);
    // « Patient ; calme ce matin » ouvre une phrase, pas une ligne de saisie.
    if (_designeQuelquUn(libelle) &&
        _phraseAVirgules(text.substring(l.start, l.end), sep)) {
      continue;
    }
    // « Oui » et « Non » n'apprennent aucun nom : appris, ils masquaient chaque
    // « non » de la prose. Ne rien ajouter ne démasque rien.
    if (_reponsesDeCellule
        .contains(_normalise(text.substring(d.start, d.end)))) {
      continue;
    }
    rangs.add((libelle, d));
  }
  // « EHPAD Les Tilleuls⏎Nom;X » : une seule ligne sous un titre. Sans titre,
  // « Nom;Aspirine » reste un étiquetage quelconque.
  if (nom && j == i + 1) {
    for (var k = i - 1; k >= 0 && k >= i - 3; k--) {
      prouve = prouve ||
          text.substring(lignes[k].start, lignes[k].end).trim().isNotEmpty;
    }
  }
  if (!prouve || rangs.isEmpty) return null;
  // « Nom;Poste » en tête de bloc est un en-tête de tableau, pas une saisie.
  final premiere = rangs.first.$2;
  if (_designeQuelquUn(rangs.first.$1) &&
      _estUnEntete(text.substring(premiere.start, premiere.end))) {
    rangs.removeAt(0);
  }
  return (rangs, j);
}

/// Libellés qu'aucun patronyme ne porte, avec la forme de leur valeur : la
/// preuve qu'un bloc est un formulaire (P2-1070). « Ville », « Mail »,
/// « Portable » ou « Tél. » peuvent être des patronymes : « Ville;Dole » sous
/// « Nom;Antenne » est un rang de tableau, ils ne prouvent rien.
const _preuvesDeTelephone = {
  'telephone', 'telephonefixe', 'telephoneportable', 'telephonedomicile', //
  'numerodetelephone', 'numerotelephone', 'ndetelephone', 'nodetelephone', //
};

/// Vrai si [libelle] ne peut pas être un patronyme et que [valeur] a la forme
/// qu'il annonce (« Code postal;25000 »). Sans une telle ligne, le doute reste
/// et la lecture en tableau est conservée.
bool _prouveUnFormulaire(String libelle, String valeur) {
  if (libelle == 'codepostal') return _unCodePostal.hasMatch(valeur);
  if (libelle == 'email' || libelle == 'courriel') {
    return _unCourriel.hasMatch(valeur);
  }
  if (_preuvesDeTelephone.contains(libelle)) {
    return _unTelephone.hasMatch(valeur);
  }
  return (libelle == 'datedenaissance' || libelle == 'datenaissance') &&
      _uneDate.hasMatch(valeur);
}

/// Preuves propres aux blocs « libellé : valeur » (P2-1415) : « Tél. : »,
/// « Portable : » et « Mail : » peuvent être des patronymes dans un tableau,
/// mais suivis d'un deux-points et d'un numéro ou d'une adresse, ce sont des
/// lignes de saisie. Sans elles, « Référent : Quorvaux » restait en clair.
bool _prouveUnBlocADeuxPoints(String libelle, String valeur) {
  if (libelle == 'tel' || libelle == 'portable') {
    return _unTelephone.hasMatch(valeur);
  }
  return libelle == 'mail' && _unCourriel.hasMatch(valeur);
}

final _unCodePostal = RegExp(r'^[0-9]{5}$');
final _unCourriel = RegExp(r'^[^@\s]+@[^@\s]+\.[A-Za-z]{2,}$');
final _unTelephone = RegExp(
    r'^(?:\+33[ .\u00A0\u202F-]?|0)[1-9](?:[ .\u00A0\u202F-]?[0-9]{2}){4}$');
final _uneDate = RegExp(r'^[0-3]?[0-9][/.-][01]?[0-9][/.-](?:19|20)[0-9]{2}$');

/// Valeurs des libellés de personne de tous les formulaires à deux colonnes de
/// [text]. Cette lecture **ajoute** : la lecture en tableau n'est écartée que
/// par [_cellulesDeColonnes], quand une ligne prouve le formulaire. Elle est
/// lue sous le témoin des en-têtes soudés, pour que la façade l'unisse à la
/// lecture sans elle. Avec [pourApprendre], une colonne « Prénom » ne rend rien
/// (P2-845).
List<CelluleNom> _valeursDeFormulaire(String text,
    {bool pourApprendre = false}) {
  if (drapeau(_cleSansSoudees) == true || drapeau(_cleSansPersonnes) == true) {
    return const [];
  }
  final lignes = _lignes(text);
  final sortie = <CelluleNom>[];
  for (final sep in _separateurs) {
    for (var i = 0; i < lignes.length; i++) {
      // P2-1084 : un libellé inconnu écarte la lecture stricte, pas l'ajout.
      final formulaire = _formulaire(text, lignes, i, sep) ??
          _formulairePartiel(text, lignes, i, sep);
      if (formulaire == null) continue;
      for (final (libelle, c) in formulaire.$1) {
        if (!_designeQuelquUn(libelle) || c.end <= c.start) continue;
        if (pourApprendre &&
            (_colonnesDePrenoms.contains(libelle) ||
                _colonnesDePrenomsSoudes.contains(libelle))) {
          continue;
        }
        final valeur = text.substring(c.start, c.end);
        final n = _normalise(valeur);
        if (n.isEmpty ||
            valeur.length > 60 ||
            _sansValeur.contains(n) ||
            _reponsesDAttente.contains(n) ||
            (_colonnesDePersonnes.contains(libelle) &&
                !_peutEtreUnePersonne(valeur))) {
          continue;
        }
        final suite = _libellesDeSuite.contains(libelle);
        final proche = suite || _libellesDeProche.contains(libelle);
        if (proche || _libellesDeRole.contains(libelle)) {
          sortie.addAll(_nomsDeRole(text, c,
              pourApprendre: pourApprendre, proche: proche, suite: suite));
        } else {
          sortie.add(c);
        }
      }
      i = formulaire.$2 - 1;
    }
  }
  if (sortie.isNotEmpty) {
    signale<TemoinPersonnes>(_cleTemoinSoudees, (t) => t.appliquee = true);
  }
  return sortie;
}

/// « Libellé : valeur », puce et gras compris. Le libellé est court et sans
/// autre séparateur : une phrase qui porte un deux-points n'en est pas une.
final _ligneADeuxPoints =
    RegExp(r'^[ \t\u00A0\u202F]*(?:[-*•–][ \t\u00A0\u202F]+)?'
        r'([^:;|\t\n]{1,40}):[ \t\u00A0\u202F]*(.*)$');

/// Valeurs des libellés de rôle et de proche d'un formulaire à deux-points
/// (P2-1119) : « Tuteur : Quorvaux » sous « Nom : Allard » restait en clair.
///
/// Un bloc est une suite de lignes « libellé : valeur », lignes vides
/// comprises ; une ligne de prose le ferme. Il n'est lu que si l'une de ses
/// lignes nomme une personne (« Nom : Allard ») ou prouve un formulaire
/// ([_prouveUnFormulaire]) : « Contact : Mediapart » seul reste lisible. Lecture
/// **ajoutée**, sous le témoin des en-têtes soudés. Les mots sont choisis par
/// [_nomsDeRole], qui écarte les réponses ordinaires.
List<CelluleNom> _rolesADeuxPoints(String text, {bool pourApprendre = false}) {
  if (drapeau(_cleSansSoudees) == true || drapeau(_cleSansPersonnes) == true) {
    return const [];
  }
  final sortie = <CelluleNom>[];
  final roles = <CelluleNom>[];
  var prouve = false;
  // Deux lignes de rôle qui se suivent (P2-1225).
  var suivies = false;

  void ferme() {
    if (prouve) {
      for (final c in roles) {
        // Un deux-points s'écrit aussi en prose : toutes les réponses
        // ordinaires des proches et des soignants sont écartées, quel que soit
        // le libellé.
        sortie.addAll(_nomsDeRole(text, c,
            pourApprendre: pourApprendre,
            proche: true,
            suite: true,
            courant: true));
      }
    }
    roles.clear();
    prouve = false;
    suivies = false;
  }

  for (final l in _lignes(text)) {
    final ligne = text.substring(l.start, l.end);
    if (ligne.trim().isEmpty) continue;
    final m = _ligneADeuxPoints.firstMatch(ligne);
    if (m == null) {
      ferme();
      continue;
    }
    final libelle = _normalise(m[1]!);
    final valeur = m[2]!.replaceAll('*', ' ').trim();
    if (valeur.isEmpty) continue;
    final role = _libellesDeRole.contains(libelle) ||
        _libellesDeProche.contains(libelle) ||
        _libellesDeSuite.contains(libelle);
    prouve = prouve ||
        role && suivies ||
        _estLibelleDePersonne(libelle) ||
        libelle == 'nometprenom' ||
        libelle == 'prenometnom' ||
        _prouveUnFormulaire(libelle, valeur) ||
        _prouveUnBlocADeuxPoints(libelle, valeur);
    if (role && !_reponsesDAttente.contains(_normalise(valeur))) {
      // `.*` va jusqu'au bout de la ligne : la valeur la termine.
      roles.add((start: l.end - m[2]!.length, end: l.end));
    }
    suivies = role;
  }
  ferme();
  if (sortie.isNotEmpty) {
    signale<TemoinPersonnes>(_cleTemoinSoudees, (t) => t.appliquee = true);
  }
  return sortie;
}

/// Découpe en lignes sans copier le texte.
List<CelluleNom> _lignes(String text) {
  final lignes = <CelluleNom>[];
  var debut = 0;
  while (debut <= text.length) {
    var fin = text.indexOf('\n', debut);
    if (fin == -1) fin = text.length;
    var e = fin;
    if (e > debut && text[e - 1] == '\r') e--;
    lignes.add((start: debut, end: e));
    debut = fin + 1;
  }
  return lignes;
}

const _separateursDEntete = [';', '\t', '|', ','];

/// P2-1751 : un en-tête entre guillemets qui passe à la ligne (« "Date de⏎
/// naissance" ») ne fait qu'une ligne : coupé, ses colonnes étaient perdues et
/// les dates restaient en clair. Seule la tête d'un bloc est recollée (début du
/// texte, ou sous une ligne sans le séparateur), sur quatre lignes et 400
/// caractères au plus : une case de données sur deux lignes reste refusée.
List<CelluleNom> _enTetesRecolles(String text, List<CelluleNom> lignes) {
  bool ouverte(int debut, int fin, String sep) =>
      _cellules(text, debut, fin, sep, seulsLitteraux: true) == null;
  final sortie = <CelluleNom>[];
  var i = 0;
  while (i < lignes.length) {
    var ligne = lignes[i];
    var suivante = i + 1;
    for (var j = i + 1; j < lignes.length && j < i + 4; j++) {
      final fin = lignes[j].end;
      if (fin - ligne.start > 400) break;
      final entier = text.substring(ligne.start, fin);
      final sep = _separateursDEntete.where(entier.contains).firstOrNull;
      if (sep == null) continue;
      if (!ouverte(ligne.start, lignes[i].end, sep) ||
          (i > 0 &&
              text
                  .substring(lignes[i - 1].start, lignes[i - 1].end)
                  .contains(sep))) {
        break;
      }
      if (ouverte(ligne.start, fin, sep)) continue;
      // Seulement devant une rangée de même largeur, lue comme une donnée (le
      // séparateur final d'un export est toléré, P2-1216) : sur une vue aux
      // lignes recollées, l'en-tête suivi de la première rangée faisait refuser
      // un tableau cohérent.
      final nb =
          _cellules(text, ligne.start, fin, sep, seulsLitteraux: true)?.length;
      if (nb == null || j + 1 >= lignes.length) break;
      final dessous = lignes[j + 1];
      if (_cellulesDeDonnees(text, dessous.start, dessous.end, sep, nb,
              refuse: (_) => false)?.length !=
          nb) {
        break;
      }
      ligne = (start: ligne.start, end: fin);
      suivante = j + 1;
      break;
    }
    sortie.add(ligne);
    i = suivante;
  }
  return sortie;
}

List<CelluleNom> _cellulesDeColonnes(
  String text,
  bool Function(String) estColonne, {
  required bool filtrerNoms,
  // Faux pour une lecture qui avale le refus de P2-1158 : elle perdrait tout
  // ce qu'elle lisait.
  bool refuseLargeur = true,
  bool Function(String ligne, String sep)? refuseEntete,
  // P2-1749 : en « ; » et « , », poursuivre après des lignes vides.
  bool traverseVides = false,
}) {
  List<CelluleNom> lire(List<CelluleNom> lignes) => _cellulesSurLignes(
        text,
        lignes,
        estColonne,
        filtrerNoms: filtrerNoms,
        refuseLargeur: refuseLargeur,
        refuseEntete: refuseEntete,
        traverseVides: traverseVides,
      );
  final lignes = _lignes(text);
  final lues = lire(lignes);
  // P2-1751 : la lecture à en-tête recollé **s'ajoute** à la lecture des lignes
  // telles qu'elles sont, sans la remplacer. Un formulaire « Rubrique;"Valeur⏎
  // saisie" » ou un titre cité au-dessus d'un tableau gardent ainsi tout ce qui
  // y était masqué.
  if (!text.contains('"')) return lues;
  final recollees = _enTetesRecolles(text, lignes);
  if (recollees.length == lignes.length) return lues;
  final deja = lues.toSet();
  try {
    return [...lues, ...lire(recollees).where((c) => !deja.contains(c))];
  } on TableauAmbiguException {
    // Des appelants rattrapent ce refus et rendent une liste vide : il ferait
    // repartir en clair ce que la lecture ordinaire a trouvé. Sans rien de
    // lu, le refus passe (règle 4).
    if (lues.isEmpty) rethrow;
    return lues;
  }
}

List<CelluleNom> _cellulesSurLignes(
  String text,
  List<CelluleNom> lignes,
  bool Function(String) estColonne, {
  required bool filtrerNoms,
  required bool refuseLargeur,
  required bool Function(String ligne, String sep)? refuseEntete,
  required bool traverseVides,
}) {
  if (drapeau(_cleSansRefusDeLaFacade) == true) refuseLargeur = false;

  final sortie = <CelluleNom>[];
  var i = 0;
  while (i < lignes.length) {
    final entete = _entete(text, lignes[i], estColonne, refuseEntete);
    if (entete == null || i + 1 >= lignes.length) {
      i++;
      continue;
    }
    var (sep, colonnes, nbColonnes) = entete;
    // P2-1070 : un bloc qu'une ligne prouve être un formulaire n'est pas un
    // tableau, ses libellés restent lisibles. Ses noms sont lus par
    // [_valeursDeFormulaire]. Sans preuve, la lecture en tableau reste.
    final formulaire = filtrerNoms && nbColonnes == 2
        ? _formulaire(text, lignes, i, sep)
        : null;
    if (formulaire != null &&
        formulaire.$1.any((r) =>
            _prouveUnFormulaire(r.$1, text.substring(r.$2.start, r.$2.end)))) {
      i = formulaire.$2;
      continue;
    }
    // Première ligne de données : elle doit avoir la forme de l'en-tête, sinon
    // ce n'est pas un tableau (phrase qui commence par « Nom, prénom… »).
    final html = sep.contains('\u001F');
    final premiere = _cellulesDeDonnees(
        text, lignes[i + 1].start, lignes[i + 1].end, sep, nbColonnes,
        refuse: (s) => html && s != null && s.length > 1);
    if (premiere == null || premiere.length != nbColonnes) {
      // Tableau HTML (séparateurs U+001E/U+001F posés par la vue de détection) :
      // la structure est certaine, une ligne de largeur différente (cellule
      // fusionnée, colonne manquante) est un refus, non un texte ordinaire.
      if (html && premiere != null && premiere.length > 1) {
        throw TableauAmbiguException(
          i + 2,
          '${premiere.length} colonnes au lieu de $nbColonnes',
        );
      }
      // P2-1158 : hors HTML, ce rang faisait ignorer tout le tableau sans rien
      // dire, noms en clair. Refus quand l'en-tête et le rang ont une forme de
      // tableau ; une phrase reste un texte ordinaire.
      // Pas dans la lecture sans colonnes de personnes, qui ne tolère pas le
      // guillemet seul (P2-969) : la lecture normale décide. Ni au milieu d'un
      // bloc : une ligne sous une ligne à même séparateur n'est pas un en-tête.
      if (refuseLargeur &&
          filtrerNoms &&
          !html &&
          drapeau(_cleSansPersonnes) != true &&
          !(i > 0 && _porte(text, lignes[i - 1], sep))) {
        if (_premierRangAmbigu(text, lignes, i, sep, premiere, nbColonnes) &&
            !_toutesDesSaisies(text, lignes, i, i + 1)) {
          throw TableauAmbiguException(
            i + 2,
            premiere == null
                ? 'guillemet non fermé'
                : '${premiere.length} colonnes au lieu de $nbColonnes',
          );
        }
        // Le nom resté seul sous l'en-tête, sans rang après lui : masqué.
        if (premiere != null &&
            premiere.length == 1 &&
            _sansChiffreNiEspace(text, lignes[i], sep)) {
          final seul = _nomSeulEnFin(text, lignes, i + 1);
          if (seul != null) sortie.add(seul);
        }
      }
      i++;
      continue;
    }
    // P2-1137 : « Nom;Quorvaux » puis « Statut;actif » : deux colonnes dont la
    // première ne porte que des libellés. Un seul autre mot dans cette colonne,
    // ou un en-tête de colonne à droite (« Nom;Poste »), et rien ne change.
    var libellesSeuls = filtrerNoms &&
        nbColonnes == 2 &&
        colonnes.length == 1 &&
        colonnes.first == 0;
    if (libellesSeuls) {
      // Lecture de [_entete] : la stricte échoue sur un guillemet seul.
      final l = lignes[i];
      final cellules = _cellulesDEntete(
              text, l.start, l.end, sep, text.substring(l.start, l.end))
          .$1!;
      final droite = _interieur(text, cellules.last);
      libellesSeuls = !_estUnEntete(text.substring(droite.start, droite.end));
    }
    final aRendre = <CelluleNom>[];
    var j = i + 1;
    // Après une ligne vide, rien n'est refusé : ce qui ne prolonge pas le
    // tableau le termine, comme avant P2-1749.
    var repris = false;
    var chiffres = false; // une rangée lue porte un chiffre
    for (; j < lignes.length; j++) {
      final l = lignes[j];
      if (_blancs(text, l.start, l.end) ||
          text.substring(l.start, l.end) == '\r') {
        final k = traverseVides &&
                (sep == ';' || sep == ',') &&
                drapeau(_cleSansReprise) != true
            ? _repriseApresVide(
                text, lignes, j, sep, nbColonnes, colonnes, chiffres)
            : null;
        if (k == null) {
          if (l.start == l.end) break; // ligne vide : fin du tableau
        } else {
          repris = true;
          signale<TemoinPersonnes>(
              _cleTemoinReprise, (t) => t.appliquee = true);
          j = k - 1;
          continue;
        }
      }
      // Après une reprise, un en-tête n'est jamais consommé comme une rangée :
      // la boucle principale doit le lire, sans quoi son tableau partait en
      // clair (sonde de #2470).
      if (repris && _entete(text, l, estColonne, refuseEntete) != null) break;
      // Une ligne d'une seule cellule termine le tableau sans refus.
      final cells = _cellulesDeDonnees(text, l.start, l.end, sep, nbColonnes,
          refuse: (s) => s == null || s.length != 1);
      if (repris &&
          (cells == null ||
              cells.length != nbColonnes ||
              _suiteDePhrase(text, cells) ||
              _finDeSuite(text, cells))) {
        break;
      }
      if (cells == null) {
        throw TableauAmbiguException(j + 1, 'guillemet non fermé');
      }
      if (cells.length != nbColonnes) {
        // Une ligne sans séparateur est du texte qui suit le tableau, sauf un
        // nom seul suivi d'un rang juste : c'est un rang tronqué, et s'arrêter
        // là laisserait en clair les rangs suivants (P2-1158).
        if (cells.length == 1 &&
            !(refuseLargeur &&
                filtrerNoms &&
                !html &&
                drapeau(_cleSansPersonnes) != true &&
                _tableauReprend(text, lignes, j, sep, nbColonnes))) {
          // Un nom seul qui finit le tableau est un rang tronqué : masqué.
          if (j > i + 1 &&
              refuseLargeur &&
              filtrerNoms &&
              !html &&
              drapeau(_cleSansPersonnes) != true) {
            final seul = _nomSeulEnFin(text, lignes, j);
            if (seul != null) sortie.add(seul);
          }
          break;
        }
        // P2-1237 : « Client : X, né le … » n'est pas un en-tête. Les cellules
        // déjà lues restent masquées.
        if (_toutesDesSaisies(text, lignes, i, j)) break;
        // P2-1272 : un second tableau, d'une autre largeur, commence ici.
        // Ce qui précède doit être une liste à en-tête connu, ou un formulaire
        // dont les valeurs sont lues : « Nom ; Quorvaux » pris pour un en-tête
        // laisserait le nom partir en clair là où le texte était refusé.
        if (!html &&
            (_cellulesDEnTetesSurs(text, lignes[i], sep) != null ||
                _formulaireEnLettresLatines(text, lignes, i, sep)) &&
            _ouvreUnAutreTableau(text, lignes, j, sep)) {
          break;
        }
        throw TableauAmbiguException(
          j + 1,
          '${cells.length} colonnes au lieu de $nbColonnes',
        );
      }
      chiffres =
          chiffres || text.substring(l.start, l.end).contains(_unChiffre);
      // P2-1805 : un second en-tête collé sous le tableau, de même largeur. Ses
      // colonnes **s'ajoutent** à celles du premier : un rang de catégorie
      // (« Poste;Nom ») ressemble à un en-tête, et les remplacer faisait
      // repartir en clair les noms des rangs suivants.
      if (drapeau(_cleSansSecondEntete) != true &&
          _rangDIntitules(text, cells)) {
        final autre = _entete(text, l, estColonne, refuseEntete);
        if (autre != null && autre.$1 == sep && autre.$3 == nbColonnes) {
          colonnes = {...colonnes, ...autre.$2}.toList()..sort();
          signale<TemoinPersonnes>(
              _cleTemoinSecondEntete, (t) => t.appliquee = true);
          continue;
        }
      }
      for (final k in colonnes) {
        final c = _interieur(text, cells[k]);
        if (c.end <= c.start) continue;
        final valeur = text.substring(c.start, c.end);
        final n = _normalise(valeur);
        if (filtrerNoms) {
          if (n.isEmpty ||
              _sansValeur.contains(n) ||
              _colonnesDeNoms.contains(n)) {
            continue;
          }
        } else if (valeur.trim().isEmpty) {
          continue;
        }
        if (valeur.length > 60) continue;
        if (libellesSeuls) {
          libellesSeuls = _estLibelle(n) ||
              _designeQuelquUn(n) ||
              _libellesSansPatronyme.contains(n);
          // « Référent 王伟 » se normalise en « referent » : le nom resterait
          // en clair (sonde de #1734).
          if (_libellesSansPatronyme.contains(n) &&
              _lettresLatines.hasMatch(valeur)) {
            aRendre.add(c);
          }
        }
        sortie.add(c);
      }
    }
    if (libellesSeuls) aRendre.forEach(sortie.remove);
    i = j;
  }
  return sortie;
}

/// Mots qui, sous une colonne lue, closent une liste au lieu de la prolonger
/// (« Total;;12 », « Cordialement;; »). Liste courte : un mois ou un jour sont
/// aussi des patronymes, et arrêter la reprise laisserait la suite en clair.
const _piedsDeListe = {
  'total', 'soustotal', 'cordialement', 'merci', 'bonjour', 'fin', 'page', //
  'effectif',
};

/// Étiquettes qui, en tête d'une ligne, annoncent une donnée et non une rangée.
const _etiquettesDeLigne = {'cp', 'poids', 'taille', 'chambre'};

/// Vrai si la ligne [cellules], après une ligne vide, n'est pas la suite de la
/// liste : case vide en tête (second tableau à coin vide), pied, étiquette, ou
/// rien que des mots ordinaires (« Gants;200 »). Un prénom la garde dans la
/// liste. Coût : une rangée dont le nom est aussi un mot courant, sans prénom,
/// reste en clair comme avant P2-1749.
bool _finDeSuite(String text, List<CelluleNom> cellules) {
  final valeurs = [
    for (final brute in cellules)
      text.substring(_interieur(text, brute).start, _interieur(text, brute).end)
  ];
  if (valeurs.first.isEmpty) return true;
  final tete = _normalise(valeurs.first.split(_entreMots).first);
  if (_piedsDeListe.contains(tete) || _etiquettesDeLigne.contains(tete)) {
    return true;
  }
  var mots = 0;
  for (final valeur in valeurs) {
    for (final mot in valeur.split(_entreMots)) {
      // Les nombres et les matricules (« BK4821 ») ne disent rien.
      if (mot.isEmpty || _unChiffre.hasMatch(mot)) continue;
      final plat = _normalise(mot);
      if (plat.isEmpty) continue;
      if (frenchFirstNames.contains(mot.toLowerCase()) ||
          !estMotCourant(plat)) {
        return false;
      }
      mots++;
    }
  }
  return mots > 0;
}

/// Vrai si une cellule, la première exceptée, commence par un blanc puis une
/// minuscule : de la prose à virgules (« Pour information, la réunion… »), pas
/// une rangée. « Quorvaux, Julie » reste une rangée.
bool _suiteDePhrase(String text, List<CelluleNom> cellules) => cellules
    .skip(1)
    .any((c) => _blancPuisMinuscule.hasMatch(text.substring(c.start, c.end)));

final _blancPuisMinuscule = RegExp(r'^[ \t\u00A0\u202F]+[a-zà-ÿ]');

/// Ligne où le tableau reprend après les lignes vides qui commencent en [j]
/// (P2-1749), ou `null`. Dans un CSV, une ligne réellement vide au milieu d'une
/// liste laissait la moitié des noms et des matricules en clair, sans refus.
///
/// La reprise exige une rangée de [nbColonnes] cellules qui n'est pas un
/// en-tête : un en-tête porte un intitulé connu sous une colonne lue, ou n'a
/// aucun chiffre et soit un intitulé connu ailleurs, soit toutes ses cases
/// remplies sous un tableau dont les rangées ont des chiffres. Le coût reste
/// linéaire : les lignes sautées ne sont pas relues.
int? _repriseApresVide(String text, List<CelluleNom> lignes, int j, String sep,
    int nbColonnes, List<int> colonnes, bool chiffres) {
  var k = j;
  while (k < lignes.length &&
      text.substring(lignes[k].start, lignes[k].end).trim().isEmpty) {
    k++;
  }
  if (k == lignes.length) return null;
  final l = lignes[k];
  final cellules = _sansVidesEnTrop(
      text, _cellules(text, l.start, l.end, sep), sep, nbColonnes);
  if (cellules == null ||
      cellules.length != nbColonnes ||
      _suiteDePhrase(text, cellules) ||
      _finDeSuite(text, cellules)) {
    return null;
  }
  final valeurs = [
    for (final brute in cellules)
      text.substring(_interieur(text, brute).start, _interieur(text, brute).end)
  ];
  if (colonnes.any((c) =>
      _estUnEntete(valeurs[c]) ||
      _piedsDeListe.contains(_normalise(valeurs[c].split(_entreMots).first)))) {
    return null;
  }
  if (valeurs.any(_unChiffre.hasMatch)) return k;
  if (valeurs.any(_estUnEntete)) return null;
  if (chiffres && !valeurs.any((v) => v.isEmpty)) return null;
  return k;
}

/// Vrai si toutes les cellules remplies du rang, au moins deux, sont des
/// intitulés connus en entier (P2-1805). Une ligne de données qui contient le
/// mot « Nom » garde au moins une valeur qui n'en est pas un.
bool _rangDIntitules(String text, List<CelluleNom> cells) {
  var intitules = 0;
  for (final cellule in cells) {
    final c = _interieur(text, cellule);
    final n = _normalise(text.substring(c.start, c.end));
    if (n.isEmpty) continue;
    if (!_entetesDeColonne.contains(n) &&
        !_colonnesDeNoms.contains(n) &&
        !_colonnesDePersonnes.contains(n) &&
        !_colonnesDePrenoms.contains(n) &&
        !_colonnesDeNaissance.contains(n) &&
        !_colonnesDIdentifiants.contains(n)) {
      return false;
    }
    intitules++;
  }
  return intitules >= 2;
}

/// Une saisie « libellé : valeur », puce et gras compris : deux-points entouré
/// d'un blanc à droite, libellé court et sans virgule ni autre séparateur.
final _saisie = RegExp(
    r'^[ \t\u00A0\u202F]*(?:[-*•–][ \t\u00A0\u202F]+)?(?:\*\*|__)?'
    r'\p{L}[^:;|,\t\n]{0,39}:(?:\*\*|__)?[ \t\u00A0\u202F]+\S',
    unicode: true);

/// Vrai si les lignes [i] à [j] sont toutes des saisies : un texte en
/// « libellé : valeur », dont les virgules ne font pas des colonnes (P2-1237).
/// Un seul autre rang, et le refus du tableau reste.
bool _toutesDesSaisies(String text, List<CelluleNom> lignes, int i, int j) {
  for (var k = i; k <= j; k++) {
    if (!_saisie.hasMatch(text.substring(lignes[k].start, lignes[k].end))) {
      return false;
    }
  }
  return true;
}

/// Vrai si [ligne] contient [sep].
bool _porte(String text, CelluleNom ligne, String sep) {
  for (var k = ligne.start; k < ligne.end; k++) {
    if (sep.contains(text[k])) return true;
  }
  return false;
}

/// Vrai si le premier rang sous l'en-tête de la ligne [i], d'une autre largeur
/// ([cellules], `null` pour un guillemet resté ouvert), appartient à un tableau
/// de noms (P2-1158). Refuser une phrase bloquerait l'envoi à tort. Une ligne
/// d'une seule cellule finit le tableau, sauf si un rang juste le reprend
/// (P2-1179). À virgules, la première virgule du rang s'écrit comme celle de
/// l'en-tête (« Merci, à bientôt » sous « Nom,Poste » est une phrase) ;
/// ailleurs, le rang s'ouvre sur une cellule courte, pas sur une phrase.
bool _premierRangAmbigu(
  String text,
  List<CelluleNom> lignes,
  int i,
  String sep,
  List<CelluleNom>? cellules,
  int nbColonnes,
) {
  final haut = text.substring(lignes[i].start, lignes[i].end);
  final bas = text.substring(lignes[i + 1].start, lignes[i + 1].end);
  // « Nom⇥: Quorvaux » est une saisie « libellé : valeur », pas un en-tête.
  if (_phraseAVirgules(haut, sep) || _celluleADeuxPoints(haut, sep)) {
    return false;
  }
  if (cellules != null && cellules.length == 1) {
    return _sansChiffreNiEspace(text, lignes[i], sep) &&
        _tableauReprend(text, lignes, i + 1, sep, nbColonnes);
  }
  final espacee = sep == ',' && _premiereVirguleEspacee(haut);
  final cases = bas.split(RegExp('[$sep]'));
  if (sep == ',') {
    if (_premiereVirguleEspacee(bas) != espacee) return false;
    // « Nom, Prénom » s'écrit comme une phrase : les cellules la départagent,
    // et « Bonjour, je reviens vers vous » reste une phrase.
    if (espacee && (!cases.every(_courte) || _ligneOrdinaire(cases.first))) {
      return false;
    }
  } else if (!_courte(cases.first)) {
    return false;
  }
  // « Nom, Prénom » en titre, puis la vraie ligne d'en-tête.
  return !cases.any((c) => _estLibelleDePersonne(_normalise(c)));
}

/// Un en-tête n'a ni chiffre (« Nom;M. Le Goff 27 » est une saisie) ni, à
/// virgules, d'espace après la première.
bool _sansChiffreNiEspace(String text, CelluleNom ligne, String sep) {
  final haut = text.substring(ligne.start, ligne.end);
  return !haut.contains(_unChiffre) &&
      !(sep == ',' && _premiereVirguleEspacee(haut)) &&
      !_phraseAVirgules(haut, sep) &&
      !_celluleADeuxPoints(haut, sep);
}

/// La ligne [j] si elle porte un nom resté seul qui finit le tableau : rien ou
/// une ligne vide après elle, et aucun mot ordinaire (P2-1179).
CelluleNom? _nomSeulEnFin(String text, List<CelluleNom> lignes, int j) {
  final l = lignes[j];
  final ligne = text.substring(l.start, l.end);
  if (j + 1 < lignes.length &&
      text
          .substring(lignes[j + 1].start, lignes[j + 1].end)
          .trim()
          .isNotEmpty) {
    return null;
  }
  if (!_peutEtreUnRangTronque(ligne) || _ligneOrdinaire(ligne)) return null;
  // P2-1216 : une civilité ou un prénom connu suffisent aux détecteurs de
  // noms. La cellule, prioritaire, leur ferait perdre ce que le dossier
  // apprend (« Paul Malvaux » établit « Malvaux »).
  final v = ligne.trim();
  if (_civiliteEnTete.hasMatch(v)) return null;
  final mots = v.split(_entreMots);
  if (mots.length > 1) {
    // « Sexe féminin », « Ville Dole » : une étiquette et sa donnée.
    if (_etiquettesSeules.contains(_normalise(mots.first)) ||
        mots.any((m) => !_capitaleOuParticule.hasMatch(m)) ||
        // « Anne-Marie » : un de ses morceaux suffit.
        mots.expand((m) => [m, ...m.split('-')]).any((m) =>
            frenchFirstNames.contains(m.toLowerCase()) ||
            frenchFirstNames.contains(_normalise(m)))) {
      return null;
    }
  }
  return _interieur(text, l);
}

/// Premiers mots d'une ligne « étiquette donnée », jamais masquée comme un nom
/// resté seul (P2-1216). Liste fermée.
const _etiquettesSeules = {
  'sexe', 'ville', 'commune', 'motif', 'contact', 'mobilite', 'objet', //
  'sortie',
};

final _capitaleOuParticule =
    RegExp(r'^(?:\p{Lu}|(?:de|du|des|le|la|van|von)$|d[\x27’])', unicode: true);

/// Mots d'une ligne qui n'est pas un nom : formules de courriel, jours, mois,
/// services, sigles du soin et libellés sans valeur. Liste fermée, donc
/// incomplète ; elle ne sert qu'aux lignes d'une seule cellule et aux phrases à
/// virgules, où l'oublier ne fait que masquer ou refuser à tort.
const _motsOrdinaires = {
  'merci', 'cordialement', 'bonjour', 'bonsoir', 'salut', 'bien', 'bonne', //
  'journee', 'voila', 'vous', 'vu', 'approuve', 'completer', 'voir', 'joint',
  'jointe', 'page', 'suivante', 'suite', 'verso', 'liste', 'exemple',
  'attention', 'fin', 'total', 'effectif', 'complet', 'signaler', 'nouvelles',
  'tous', 'moment', 'neant', 'transmissions', 'observations', //
  'lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche', //
  'janvier', 'fevrier', 'mars', 'avril', 'mai', 'juin', 'juillet', 'aout', //
  'septembre', 'octobre', 'novembre', 'decembre', 'weekend', 'week', //
  'semaine', 'prochaine', 'matin', 'soir', 'midi', 'nuit', 'jour', //
  'ras', 'ide', 'as', 'ash', 'amp', 'aes', 'idec', 'uhr', 'upad', 'pasa', //
  'ehpad', 'ssr', 'usld', 'cmp', 'hdj', 'ssiad', 'ccas', 'smr', 'had', 'uga',
  'admr', 'cadre', 'sante', //
  'clinique', 'hopital', 'service', 'unite', 'foyer', 'pharmacie', 'cuisine',
  'lingerie', 'accueil', 'pole', 'residence', 'infirmerie', 'secretariat', //
  'adresse', 'date', 'chambre', 'etage', 'statut', 'mutuelle', 'tel', 'nee', //
  'inconnu', 'inconnue', 'renseigne', 'renseignee', 'aucune', 'prevue', //
  'regime', 'horaires', 'variables',
};

/// Vrai si [ligne] n'a aucune lettre (« ----- ») ou porte un mot ordinaire.
bool _ligneOrdinaire(String ligne) =>
    !_uneLettre.hasMatch(ligne) ||
    ligne
        .split(_entreMotsEtTraits)
        .any((m) => _motsOrdinaires.contains(_normalise(m)));

final _entreMotsEtTraits = RegExp(r"[ \t\u00A0\u202F\-'’]+");

bool _celluleADeuxPoints(String ligne, String sep) => ligne
    .split(RegExp('[$sep]'))
    .map((c) => c.trim())
    .any((c) => c.startsWith(':') || c.endsWith(':'));

bool _premiereVirguleEspacee(String ligne) {
  final i = ligne.indexOf(',');
  return i >= 0 && i + 1 < ligne.length && _blanc.contains(ligne[i + 1]);
}

bool _courte(String cellule) => cellule.trim().split(_entreMots).length <= 6;

/// Vrai si la ligne [j] est l'en-tête d'un autre tableau (P2-1272). Ce qui
/// suit était jusque-là refusé : la règle n'accepte que ce qu'elle sait lire.
/// - Chaque cellule est un en-tête sûr ([_cellulesDEnTetesSurs]).
/// - Les rangs ont sa largeur, au moins un, jusqu'à une ligne vide, un autre
///   en-tête sûr ou la fin du texte. Une ligne d'une seule cellule (nom resté
///   seul, prose) garde le refus.
/// - Jamais à la virgule : « Merci, Quorvaux » ferait un rang de deux cellules.
bool _ouvreUnAutreTableau(
    String text, List<CelluleNom> lignes, int j, String sep) {
  if (sep.contains(',')) return false;
  final entetes = _cellulesDEnTetesSurs(text, lignes[j], sep);
  if (entetes == null) return false;
  final titres = _cellules(text, lignes[j].start, lignes[j].end, sep)!;
  var rangs = 0;
  for (var k = j + 1; k < lignes.length; k++) {
    final l = lignes[k];
    if (l.start == l.end) break;
    final cellules = _sansVidesEnTrop(
        text, _cellules(text, l.start, l.end, sep), sep, entetes);
    if (cellules == null) return false;
    if (cellules.length != entetes) {
      if (_cellulesDEnTetesSurs(text, l, sep) == null) return false;
      break;
    }
    // Un nom sous « Heure » ou « Date » : les colonnes sont décalées, le nom
    // partirait en clair (sonde de #1876). Le refus reste.
    for (var c = 0; c < entetes; c++) {
      final entete = _interieur(text, titres[c]);
      final cellule = _interieur(text, cellules[c]);
      if (cellule.end > cellule.start &&
          _entetesChiffres
              .contains(_normalise(text.substring(entete.start, entete.end))) &&
          !text
              .substring(cellule.start, cellule.end)
              .contains(RegExp('[0-9]'))) {
        return false;
      }
    }
    rangs++;
  }
  return rangs > 0;
}

/// Nombre de cellules de [ligne] si c'est un en-tête sûr : deux cellules au
/// moins, dont une colonne de personnes que la lecture masque, et pour les
/// autres un intitulé de la liste [_entetesSansPersonne]. La cellule entière
/// doit correspondre : « Référent Quorvaux » est une donnée. `null` sinon.
int? _cellulesDEnTetesSurs(String text, CelluleNom ligne, String sep) {
  final cellules = _cellules(text, ligne.start, ligne.end, sep);
  if (cellules == null || cellules.length < 2) return null;
  var personnes = false;
  for (final brute in cellules) {
    final c = _interieur(text, brute);
    if (c.end <= c.start) return null;
    final n = _normalise(text.substring(c.start, c.end));
    if (_colonnesDeNoms.contains(n) || _colonnesDePersonnes.contains(n)) {
      personnes = true;
    } else if (!_entetesSansPersonne.contains(n)) {
      return null;
    }
  }
  return personnes ? cellules.length : null;
}

/// Colonnes dont chaque valeur porte un chiffre.
const _entetesChiffres = {
  'date', 'heure', 'heures', 'horaire', 'horaires', 'age', 'codepostal', //
  'cp', 'montant', 'total', 'quantite', 'nombre',
};

/// Intitulés dont la colonne ne désigne personne. Liste fermée : « Référent »,
/// « Médecin », « Tuteur », « Commentaire » n'y sont pas.
const _entetesSansPersonne = {
  'chambre', 'service', 'unite', 'secteur', 'site', 'date', 'heure', //
  'heures', 'horaire', 'horaires', 'jour', 'statut', 'age', 'sexe', 'ville',
  'commune', 'codepostal', 'cp', 'pays', 'poste', 'fonction', 'grade',
  'metier', 'regime', 'observation', 'numero', 'reference', 'matricule',
  'identifiant', 'id', 'montant', 'total', 'quantite', 'nombre',
};

/// Vrai si les lignes avant l'autre tableau forment un formulaire dont chaque
/// valeur qui désigne quelqu'un est en lettres latines, seules lues.
bool _formulaireEnLettresLatines(
    String text, List<CelluleNom> lignes, int i, String sep) {
  final formulaire = _formulaire(text, lignes, i, sep);
  return formulaire != null &&
      formulaire.$1.every((r) =>
          !_designeQuelquUn(r.$1) ||
          _lettresLatines.hasMatch(text.substring(r.$2.start, r.$2.end)));
}

/// Vrai si, à partir de la ligne [j], des noms restés seuls sont suivis d'un
/// rang de [nb] colonnes (P2-1158).
bool _tableauReprend(
    String text, List<CelluleNom> lignes, int j, String sep, int nb) {
  var k = j;
  while (k < lignes.length) {
    final ligne = text.substring(lignes[k].start, lignes[k].end);
    if (!_peutEtreUnRangTronque(ligne) && !_nomAvecComplement(ligne)) break;
    k++;
  }
  if (k == j || k >= lignes.length) return false;
  final cellules = _sansVidesEnTrop(
      text, _cellules(text, lignes[k].start, lignes[k].end, sep), sep, nb);
  if (cellules == null || cellules.length != nb) return false;
  // « Heure;Tâche » ouvre un autre tableau, « Cadre de santé ; EHPAD » est une
  // signature : ce ne sont pas des rangs qui reprennent (P2-1179).
  final premiere = _interieur(text, cellules.first);
  final valeur = text.substring(premiere.start, premiere.end);
  return !_estUnEntete(valeur) && !_ligneOrdinaire(valeur);
}

/// Une ligne sans séparateur qui peut être un nom resté seul : un mot, ou trois
/// au plus dont le premier a sa capitale, sans chiffre ni ponctuation, et qui
/// n'est ni un libellé connu ni une réponse vide.
bool _peutEtreUnRangTronque(String ligne) {
  final v = ligne.trim().replaceFirst(_civiliteEnTete, '');
  if (v.length > 40 || !_nomResteSeul.hasMatch(v)) return false;
  final n = _normalise(v);
  return !_sansValeur.contains(n) &&
      !_reponsesDAttente.contains(n) &&
      !_libellesSansPatronyme.contains(n) &&
      !_estUnEntete(v);
}

/// Vrai si [ligne] est un nom resté seul écrit avec un complément :
/// « J. Quorvaux », « Quorvaux (nuit) », « Quorvaux 12 », « - Quorvaux »,
/// « quorvaux anne », « de Quorvaux », « Quorvaux : » (P2-1216). Ne sert qu'à
/// voir qu'un tableau reprend après elle : sans ce rang juste, rien ne change.
bool _nomAvecComplement(String ligne) {
  if (ligne.length > 40) return false;
  final mots = ligne
      .trim()
      .replaceFirst(_civiliteEnTete, '')
      .replaceAll(_complement, ' ')
      .split(_entreMots)
      .where((m) => m.isNotEmpty)
      .toList();
  if (mots.isEmpty || mots.length > 3) return false;
  final v = mots.join(' ');
  // Trois mots sans capitale en tête font une phrase.
  if (mots.length > 2 && !_nomResteSeul.hasMatch(v)) return false;
  if (!mots.every(_motResteSeul.hasMatch) || _ligneOrdinaire(v)) return false;
  // « Version 3 », « Signature : » : un intertitre, pas un nom.
  if (mots.any((m) => _motsDIntertitre.contains(_normalise(m)))) return false;
  return _peutEtreUnRangTronque(mots.length == 1 ? v : mots.last) &&
      !_estUnEntete(v);
}

/// Mots d'un intertitre glissé entre deux tableaux. Liste fermée, propre aux
/// noms à complément : elle ne change pas ce que [_ligneOrdinaire] écarte.
const _motsDIntertitre = {
  'version', 'groupe', 'bloc', 'planning', 'signature', 'personne', //
  'personnes', 'aile', 'secteur', 'equipe', 'absent', 'absente',
};

/// Ce qui entoure un nom sans en faire partie : parenthèse, nombre, initiale,
/// tiret de liste, ponctuation finale.
final _complement = RegExp(
    r'\([^()]*\)|[0-9]+|(?<!\p{L})\p{Lu}\.|^\s*[-–—•*]+|[:.,]+\s*$',
    unicode: true);

final _motResteSeul = RegExp(r"^[\p{L}\p{M}'’\-]+$", unicode: true);

final _civiliteEnTete =
    RegExp(r'^(?:M\.|Mme|Mlle|Mr\.?|Dr\.?)[ \u00A0\u202F]+');

final _nomResteSeul = RegExp(
    r"^(?:[\p{L}\p{M}'’\-]+|\p{Lu}[\p{L}\p{M}'’\-]*(?:[ \u00A0\u202F]+[\p{L}\p{M}'’\-]+){1,2})$",
    unicode: true);

/// Cellules d'une ligne d'en-tête, et vrai si un guillemet seul y a été lu
/// comme un caractère ordinaire (P2-984, même lecture que les cellules de
/// données, [_cellules]). Un guillemet seul (« Taille (") », « Nom " »)
/// faisait ignorer tout le tableau, sans refus : les noms partaient en clair.
/// La lecture souple n'est retenue que si elle sépare **plus** de colonnes que
/// la stricte, ou si la stricte reste ouverte. Elle est signalée au témoin, et
/// la façade l'unit à la lecture sans elle : rien n'est moins masqué.
(List<CelluleNom>?, bool) _cellulesDEntete(
    String text, int debut, int fin, String sep, String brute) {
  final strictes = _cellules(text, debut, fin, sep);
  if (!brute.contains('"') || drapeau(_cleSansPersonnes) == true) {
    return (strictes, false);
  }
  final souples = _cellules(text, debut, fin, sep, seulsLitteraux: true);
  if (souples == null ||
      (strictes != null && souples.length <= strictes.length)) {
    return (strictes, false);
  }
  return (souples, true);
}

/// Reconnaît un en-tête : au moins 2 champs courts dont un nom de colonne de
/// personne. Renvoie le séparateur, les index des colonnes de noms et le
/// nombre de colonnes.
(String, List<int>, int)? _entete(
  String text,
  CelluleNom ligne,
  bool Function(String) estColonne,
  bool Function(String ligne, String sep)? refuse,
) {
  if (ligne.end - ligne.start > 400) return null;
  for (final sep in _separateurs) {
    final brute = text.substring(ligne.start, ligne.end);
    if (!sep.split('').any(brute.contains)) continue;
    if (refuse != null && refuse(brute, sep)) continue;
    final (cells, souple) =
        _cellulesDEntete(text, ligne.start, ligne.end, sep, brute);
    if (cells == null || cells.length < 2) continue;
    final colonnes = <int>[];
    var courts = true;
    for (var k = 0; k < cells.length; k++) {
      final c = _interieur(text, cells[k]);
      if (c.end - c.start > 40) courts = false;
      if (estColonne(_normalise(text.substring(c.start, c.end)))) {
        colonnes.add(k);
      }
    }
    if (courts && colonnes.isNotEmpty) {
      if (souple) {
        signale<TemoinPersonnes>(
            _cleTemoinPersonnes, (t) => t.appliquee = true);
      }
      return (sep, colonnes, cells.length);
    }
  }
  return null;
}
