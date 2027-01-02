import 'package:ecluse_core/ecluse_core.dart';

import 'mot_courant.dart';

/// Noms nus d'une liste sous « Résidents », « Présents », « Absents » ou
/// « Participants » (P2-1820, spec `agent/specs/P2-1813.md`, variante E).
///
/// Pourquoi : un patronyme inventé seul, sans civilité ni prénom, n'a aucun
/// indice de forme et restait lisible 97 fois sur 100 (P2-1807) ; l'intitulé
/// est le seul indice.
///
/// Prudence : chaque élément en forme de nom doit être absent du vocabulaire
/// courant et de [_pasDesPersonnes], et **plus de la moitié** des éléments en
/// forme de nom doivent passer ce filtre, sinon rien n'est pris. Un mot seul
/// est donc masqué s'il passe (choix du pilote, décision 412). « Équipe » est
/// écarté : ses valeurs sont souvent un roulement.
///
/// Deux lectures sont **réunies** : celle de P2-1820 (élément d'un seul mot,
/// arrêt au premier hors forme, première colonne titrée) et celle de P2-1835,
/// qui va plus loin. La seconde seule démasquait des noms : ce qu'elle lit en
/// plus renversait la majorité.
///
/// Une troisième lecture, **réunie** elle aussi (P2-1907), passe ce qui arrêtait
/// les deux premières : une espace insécable, « Aucun autre » au milieu, un nom
/// de quatre mots. Elle s'ajoute : ce qu'elle compte en plus ne peut pas
/// renverser leur majorité.
///
/// Ce qu'il rend n'est appris ni par le texte ni par le `Dossier` : un mot
/// ordinaire pris à tort ne doit pas être masqué ailleurs. Il n'est donc pas
/// dans les détecteurs par défaut ; la façade l'ajoute en tout dernier, sur les
/// seuls passages encore en clair.
final class ListeSousIntituleDetector implements EntityDetector {
  const ListeSousIntituleDetector();

  @override
  EntityType get type => EntityType.nom;

  static const String _titres = 'Résidents|RÉSIDENTS|Présents|PRÉSENTS|'
      'Absents|ABSENTS|Participants|PARTICIPANTS';

  /// La ligne entière, déjà rognée de ses blancs.
  static final RegExp _titreSeul =
      RegExp('^(?:$_titres)(?:[ \\t\u00A0\u202F]*:)?\$');
  static final RegExp _titreEnLigne =
      RegExp('^(?:$_titres)[ \\t\u00A0\u202F]*:[ \\t\u00A0\u202F]*(?=\\S)');
  static final RegExp _titreCellule = RegExp('^(?:$_titres)\$');

  /// Le « et » n'est cherché qu'au début d'une suite de blancs : sans ce
  /// retour en arrière, une longue suite coûtait le carré de sa longueur.
  static final RegExp _separateur = RegExp(r'[,;]|(?<![ \t])[ \t]+et[ \t]+');

  static const String _mot = r"(?:(?:[DLO]['’]|Mc|Mac)(?=[A-ZÀ-ÖØ-ÞŒ]))?"
      r'(?:[A-ZÀ-ÖØ-ÞŒ][a-zà-öø-ÿœ]+|[A-ZÀ-ÖØ-ÞŒ]{2,})'
      r"(?:[-'’][A-ZÀ-ÖØ-Þa-zà-öø-ÿ]+)*";

  static const String _debutDeNom =
      '(?:(?:Le|LE|La|LA|de|DE|du|DU|El|EL|Da|DA|Di|DI|Van|VAN|Von|VON)'
      '[ \\t]+)?$_mot';

  /// Un prénom et un nom, ou un nom à particule : trois mots au plus (P2-1835).
  static const String _nom = '$_debutDeNom(?:[ \\t]+$_mot){0,2}';

  /// Quatre mots : « Julie Marie Anne Zorvor » (P2-1907, troisième lecture).
  static const String _nomLong = '$_debutDeNom(?:[ \\t]+$_mot){0,3}';

  static const String _puce = r'^(?:[-–•*][ \t]*)?';

  static const String _annotation =
      r'(?:\.$|$|[ \t]*\([^()\n]*\)$|[ \t]+(?:ch\.?|chambre)[ \t]*\d+$'
      r'|[ \t]+\d{1,3} ans$|[ \t]*(?::|[ \t]-|–).*$'
      r'|[ \t]+(?:absente?|excusée?|sortie?|présente?)$)';

  /// Un élément en forme de nom, avec au plus une annotation derrière. Lu sur
  /// un élément rogné : aucun blanc libre en tête ni en fin.
  static final RegExp _element = RegExp('$_puce($_nom)$_annotation');
  static final RegExp _elementLong = RegExp('$_puce($_nomLong)$_annotation');

  /// « Aucun autre » au milieu d'une liste n'est personne et ne la ferme pas
  /// (P2-1907). Liste fermée : tout autre élément hors forme l'arrête, sans quoi
  /// la phrase qui suit serait avalée.
  static final RegExp _sansPersonne = RegExp(
      '$_puce(?:aucun[e]? autre|personne d[\'’]autre)\\.?\$',
      caseSensitive: false);

  /// « Mme Durand » : la civilité la fait masquer ailleurs, mais la liste ne
  /// s'arrête pas à elle (P2-1835).
  static final RegExp _elementCivil = RegExp(
      '$_puce(?:Mme|Mlle|M\\.|MM\\.|Mr\\.?|Madame|Monsieur|Mademoiselle|Dr\\.?)'
      '[ \\t]*$_nom$_annotation');

  /// L'élément de P2-1820 : un mot, avec au plus un article ou une particule.
  static final RegExp _elementCourt =
      RegExp('$_puce((?:(?:Le|LE|La|LA|de|DE|du|DU|El|EL)[ \\t]+)?'
          '(?:[A-ZÀ-ÖØ-Þ][a-zà-öø-ÿ]+|[A-ZÀ-ÖØ-Þ]{2,})'
          r"(?:[-'’][A-ZÀ-ÖØ-Þa-zà-öø-ÿ]+)*)"
          '$_annotation');

  /// « Lovenox : 1 par jour » sous la liste : un traitement de [_traitements]
  /// suivi de sa seule fréquence n'est pas la ligne d'une personne. Les deux
  /// conditions : « Zorvor : 2 par jour » (passages, visites) reste masqué.
  static final RegExp _frequence = RegExp(
      r'(?::|[ \t]-|–)[ \t]*\d+[ \t]*(?:x[ \t]*|fois[ \t]+)?(?:par[ \t]+|/[ \t]*)'
      r'(?:jour|j|semaine)[ \t]*\.?$');

  /// Liste fermée, sans accent : un patronyme a la même forme qu'un
  /// médicament, la fréquence seule ne les départage pas.
  static const Set<String> _traitements = {
    'lovenox', 'doliprane', 'dafalgan', 'efferalgan', 'paracetamol', //
    'levothyrox', 'kardegic', 'previscan', 'eliquis', 'xarelto', 'insuline',
    'lasilix', 'metformine', 'tramadol', 'morphine', 'forlax', 'movicol',
    'seresta', 'xanax', 'lexomil', 'stilnox', 'imovane', 'risperdal',
    'haldol', 'loxapac', 'tercian', 'mopral', 'inexium', 'lantus',
    'novorapid', 'keppra', 'leponex',
  };

  static bool _estUnTraitement(String element) {
    final m = _element.firstMatch(element);
    return m != null &&
        _traitements.contains(_plat(m.group(1)!)) &&
        _frequence.hasMatch(element);
  }

  /// Intitulés de colonne qui suivent un titre sur une rangée sans rien dessous.
  static const Set<String> _colonnes = {
    'chambre', 'total', 'gir', 'nom', 'prenom', 'date', 'heure', 'lieu', //
    'observation', 'observations', 'commentaire', 'commentaires', 'remarques',
    'visa', 'signature', 'etage', 'unite', 'service', 'motif', 'poste',
    'fonction', 'horaire', 'regime', 'age',
  };

  /// Ce qu'une liste de service porte sous ces intitulés sans être une
  /// personne et que le vocabulaire courant ne contient pas : beaucoup de ces
  /// mots sont aussi des patronymes. Liste fermée, sans accent.
  static const Set<String> _pasDesPersonnes = {
    'neant', 'aucun', 'aucune', 'ras', 'tous', 'toutes', 'personne', 'idem', //
    'complet', 'inchange', 'voir', 'oui', 'non', //
    'nuit', 'matin', 'soir', 'soiree', 'journee', 'midi', 'apres-midi', //
    'lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche', //
    'janvier', 'fevrier', 'mars', 'avril', 'mai', 'juin', 'juillet', 'aout',
    'septembre', 'octobre', 'novembre', 'decembre', //
    'astreinte', 'repos', 'garde', 'conge', 'conges', 'maladie', 'formation',
    'sortie', //
    'direction', 'cadre', 'infirmiere', 'infirmier', 'psychologue', 'medecin',
    'animatrice', 'animateur', 'stagiaire', 'benevole', 'kine',
    'ergotherapeute', 'famille', 'agent', 'secretariat', 'interimaire', 'ide',
    'as', 'ash', 'aes', //
    'salon', 'terrasse', 'accueil', 'jardin', 'refectoire', 'pavillon', 'aile',
    'unite', 'secteur', 'etage', //
    'repas', 'sieste', 'animation', 'toilette', 'promenade', 'lecture',
    'atelier', 'visite', 'gouter',
  };

  static final RegExp _blanc = RegExp(r'[ \t]+');

  static String _plat(String s) => s
      .toLowerCase()
      .replaceAll(RegExp('[àâä]'), 'a')
      .replaceAll(RegExp('[éèêë]'), 'e')
      .replaceAll(RegExp('[îï]'), 'i')
      .replaceAll(RegExp('[ôö]'), 'o')
      .replaceAll(RegExp('[ùûü]'), 'u')
      .replaceAll('ç', 'c');

  static bool _motOrdinaire(String nom) => nom.split(_blanc).any((mot) {
        final p = _plat(mot);
        return estMotCourant(p, aussiEs: true) ||
            _pasDesPersonnes.contains(p) ||
            (p.endsWith('s') &&
                _pasDesPersonnes.contains(p.substring(0, p.length - 1)));
      });

  @override
  List<DetectedEntity> detect(String text) {
    // Les espaces insécables valent une espace pour la troisième lecture ; une
    // pour une, les positions sont celles du texte.
    final uni = text.replaceAll(_insecable, ' ');
    return _reunis(text, [
      ..._lit(text),
      for (final e in _lit(uni, large: true)) _nom1(text, e.start, e.end),
    ]);
  }

  static final RegExp _insecable = RegExp('[\u00A0\u202F]');

  /// Une lecture des listes. [large] : « Aucun autre » est passé et un nom peut
  /// compter quatre mots (P2-1907).
  List<DetectedEntity> _lit(String text, {bool large = false}) {
    final lignes = <(int, String)>[];
    var debut = 0;
    for (final ligne in text.split('\n')) {
      lignes.add((debut, ligne));
      debut += ligne.length + 1;
    }
    final sortie = <DetectedEntity>[];
    var i = 0;
    while (i < lignes.length) {
      final (position, ligne) = lignes[i];
      final nue = ligne.trim();
      if (ligne.contains('\t')) {
        final cellules = _cellules(position, ligne);
        final colonnes = [
          for (var k = 0; k < cellules.length; k++)
            if (_titreCellule.hasMatch(cellules[k].$2)) k,
        ];
        if (colonnes.isEmpty) {
          i++;
          continue;
        }
        // « Titre ⇥ a ⇥ b » sans rangée dessous : la rangée est la liste.
        if (colonnes.first == 0 &&
            (i + 1 >= lignes.length || !lignes[i + 1].$2.contains('\t'))) {
          _prend(
              cellules.skip(1).where((c) =>
                  !_titreCellule.hasMatch(c.$2) &&
                  !_colonnes.contains(_plat(c.$2))),
              sortie,
              large: large);
          _prendCourt(cellules.skip(1), sortie,
              ecartes: {..._colonnes, ..._titresPlats});
          i++;
          continue;
        }
        var j = i + 1;
        final rangees = <List<(int, String)>>[];
        for (; j < lignes.length && lignes[j].$2.contains('\t'); j++) {
          rangees.add(_cellules(lignes[j].$1, lignes[j].$2));
        }
        _prendCourt([
          for (final r in rangees)
            if (colonnes.first < r.length) r[colonnes.first],
        ], sortie);
        // Chaque colonne titrée (P2-1835) ; une case vide ne la ferme pas :
        // deux colonnes voisines sont rarement de même hauteur.
        for (final colonne in colonnes) {
          _prend([
            for (final r in rangees)
              if (colonne < r.length && r[colonne].$2.isNotEmpty) r[colonne],
          ], sortie, large: large);
        }
        i = j;
        continue;
      }
      final debutNu = position + ligne.length - ligne.trimLeft().length;
      final enLigne = _titreEnLigne.firstMatch(nue);
      if (enLigne != null) {
        final elements = <(int, String)>[];
        var curseur = enLigne.end;
        for (final s in _separateur.allMatches(nue, enLigne.end)) {
          elements
              .add(_rogne(debutNu + curseur, nue.substring(curseur, s.start)));
          curseur = s.end;
        }
        elements.add(_rogne(debutNu + curseur, nue.substring(curseur)));
        _prend(elements, sortie, large: large);
        _prendCourt(_sansLesVides(elements, large), sortie);
        i++;
      } else if (_titreSeul.hasMatch(nue)) {
        var j = i + 1;
        final elements = <(int, String)>[];
        for (; j < lignes.length; j++) {
          final e = _rogne(lignes[j].$1, lignes[j].$2);
          // La première ligne sans forme de nom ferme la liste ; elle est
          // relue : ce peut être l'intitulé suivant.
          if (!((large ? _elementLong : _element).hasMatch(e.$2) ||
                  _elementCivil.hasMatch(e.$2) ||
                  (large && _sansPersonne.hasMatch(e.$2))) ||
              _titreSeul.hasMatch(e.$2) ||
              lignes[j].$2.contains('\t')) {
            break;
          }
          elements.add(e);
        }
        _prend(elements, sortie, large: large);
        _prendCourt(
            _sansLesVides(elements, large)
                .takeWhile((e) => _elementCourt.hasMatch(e.$2)),
            sortie);
        i = j;
      } else {
        i++;
      }
    }
    return sortie;
  }

  static List<(int, String)> _sansLesVides(
          List<(int, String)> elements, bool large) =>
      large
          ? [
              for (final e in elements)
                if (!_sansPersonne.hasMatch(e.$2)) e,
            ]
          : elements;

  static const Set<String> _titresPlats = {
    'residents', 'presents', 'absents', 'participants', //
  };

  /// Les deux lectures se recouvrent : une seule entité par passage, la plus
  /// large.
  static List<DetectedEntity> _reunis(String text, List<DetectedEntity> lus) {
    lus.sort((a, b) => a.start.compareTo(b.start));
    final sortie = <DetectedEntity>[];
    for (final e in lus) {
      if (sortie.isEmpty || e.start >= sortie.last.end) {
        sortie.add(e);
      } else if (e.end > sortie.last.end) {
        sortie.last = _nom1(text, sortie.last.start, e.end);
      }
    }
    return sortie;
  }

  static DetectedEntity _nom1(String text, int debut, int fin) =>
      DetectedEntity(
        type: EntityType.nom,
        start: debut,
        end: fin,
        value: text.substring(debut, fin),
        confidence: 0.5,
      );

  static (int, String) _rogne(int position, String s) {
    final gauche = s.trimLeft();
    return (position + s.length - gauche.length, gauche.trimRight());
  }

  static List<(int, String)> _cellules(int position, String ligne) {
    final sortie = <(int, String)>[];
    var curseur = position;
    for (final c in ligne.split('\t')) {
      sortie.add(_rogne(curseur, c));
      curseur += c.length + 1;
    }
    return sortie;
  }

  /// Lit les éléments jusqu'au premier sans forme de nom, puis garde les noms
  /// si plus de la moitié d'entre eux ne sont pas des mots ordinaires.
  void _prend(Iterable<(int, String)> elements, List<DetectedEntity> sortie,
      {required bool large}) {
    final pris = <(int, String)>[];
    var formes = 0;
    for (final (position, element) in elements) {
      if (_elementCivil.hasMatch(element) ||
          _estUnTraitement(element) ||
          (large && _sansPersonne.hasMatch(element))) {
        continue;
      }
      final m = (large ? _elementLong : _element).firstMatch(element);
      if (m == null) break;
      formes++;
      final nom = m.group(1)!;
      if (!_motOrdinaire(nom)) {
        pris.add((position + element.indexOf(nom), nom));
      }
    }
    _ajoute(pris, formes, sortie);
  }

  /// La lecture de P2-1820, telle quelle, moins les deux défauts que P2-1835
  /// retire : un intitulé de colonne ([ecartes]) et un traitement.
  void _prendCourt(
      Iterable<(int, String)> elements, List<DetectedEntity> sortie,
      {Set<String> ecartes = const {}}) {
    final pris = <(int, String)>[];
    var formes = 0;
    for (final (position, element) in elements) {
      final m = _elementCourt.firstMatch(element);
      if (m == null) break;
      formes++;
      final nom = m.group(1)!;
      if (!_motOrdinaire(nom)) {
        pris.add((position + element.indexOf(nom), nom));
      }
    }
    _ajoute([
      for (final p in pris)
        if (!ecartes.contains(_plat(p.$2)) &&
            !(_traitements.contains(_plat(p.$2)) &&
                elements.any((e) =>
                    e.$1 <= p.$1 &&
                    p.$1 < e.$1 + e.$2.length &&
                    _frequence.hasMatch(e.$2))))
          p,
    ], formes, sortie, retenus: pris.length);
  }

  static void _ajoute(
      List<(int, String)> noms, int formes, List<DetectedEntity> sortie,
      {int? retenus}) {
    if ((retenus ?? noms.length) * 2 <= formes) return;
    for (final (position, nom) in noms) {
      sortie.add(DetectedEntity(
        type: EntityType.nom,
        start: position,
        end: position + nom.length,
        value: nom,
        confidence: 0.5,
      ));
    }
  }
}
