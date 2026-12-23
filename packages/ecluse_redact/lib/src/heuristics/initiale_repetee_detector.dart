import 'package:ecluse_core/ecluse_core.dart';

/// « J. Martin » répété dans une colonne de planning ou une liste (P2-1022).
///
/// Pourquoi un détecteur à part : dans un planning, aucun libellé ni aucune
/// civilité n'annonce la personne ; la mesure P2-1010 laissait en clair 80 %
/// des patronymes de cette forme. Une ligne seule ne prouve rien (« B. Salle »)
/// : c'est la répétition à la même place qui désigne des personnes.
///
/// Règle : au moins trois lignes consécutives portent, dans la même cellule
/// (début de ligne, après une puce, ou même colonne), « initiale + mot à
/// majuscule » (ou « mot + initiale »), avec au moins deux mots différents.
/// Seul le patronyme est masqué. Les mots d'étiquette, de lieu ou de temps de
/// [_etiquettes] restent en clair, y compris quand ils sont aussi des noms de
/// famille : ils comptent comme avant cette règle.
final class InitialeRepeteeDetector implements EntityDetector {
  /// [sansPoint] : lire aussi « J Martin » et « Martin J ».
  const InitialeRepeteeDetector({this.sansPoint = true});

  final bool sansPoint;

  @override
  EntityType get type => EntityType.nom;

  static const int _seuil = 3;

  static const String _maj = 'A-ZÀ-ÖØ-ÞŒ';
  static const String _min = 'a-zß-öø-ÿœ';
  static const String _partie = '(?:[$_maj][$_min]+|[$_maj]{2,})';
  static const String _patronyme =
      '(?:(?:Le|La|De|Da|Du|El|Ben|LE|LA|DE|DA|DU|EL|BEN) )?'
      "(?:[dlDLOo]['’])?$_partie(?:[-'’]$_partie)*";

  /// Après le nom : fin de cellule, ponctuation, ou autre mot sans minuscule
  /// initiale (« J. Martin IDE »). Une phrase (« A. Faire avant midi ») est
  /// ainsi écartée.
  static const String _suite = '(?![$_maj$_min])(?![ \\u00A0]+[$_min])';

  static final RegExp _separateur = RegExp(r'\t|;|\||[ \u00A0]{2,}');
  static final RegExp _puce =
      RegExp(r'^[ \u00A0]*(?:(?:[-•*–·]|\d{1,2}[.)])[ \u00A0]+)?');

  static const Set<String> _etiquettes = {
    'salle', 'bureau', 'bâtiment', 'batiment', 'étage', 'etage', 'chambre', //
    'unité', 'unite', 'secteur', 'zone', 'aile', 'pôle', 'pole', 'service', //
    'atelier', 'groupe', 'équipe', 'equipe', 'poste', 'lit', 'niveau', //
    'porte', 'local', 'parking', 'véhicule', 'vehicule', 'chariot', //
    'repos', 'congé', 'conge', 'congés', 'conges', 'absent', 'absente', //
    'absence', 'férié', 'ferie', 'récup', 'recup', 'formation', 'maladie', //
    'matin', 'matinée', 'midi', 'après', 'apres', 'soir', 'soirée', 'nuit', //
    'jour', 'journée', 'semaine', 'garde', 'astreinte', 'renfort', //
    'réunion', 'reunion', 'repas', 'sortie', 'visite', 'toilette', //
    'lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche', //
    'janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', //
    'septembre', 'octobre', 'novembre', 'décembre', //
  };

  @override
  List<DetectedEntity> detect(String text) {
    // Deux lectures séparées : « initiale devant » et « initiale derrière ».
    final devant = RegExp(
        '^[$_maj]${sansPoint ? r'(?:\.[ \u00A0]?|[ \u00A0])' : r'\.[ \u00A0]?'}'
        '($_patronyme)$_suite');
    final derriere = RegExp('^($_patronyme)[ \\u00A0][$_maj]'
        '${sansPoint ? r'(?:\.|(?![\wÀ-ÿ.]))' : r'\.'}$_suite');

    final out = <DetectedEntity>[];
    for (final forme in [devant, derriere]) {
      // Par rang de cellule : la suite de lignes consécutives en cours.
      var suites = <int, List<(int, String)>>{};
      void vide(List<(int, String)> suite) {
        if (suite.length < _seuil) return;
        if ({for (final (_, nom) in suite) nom.toLowerCase()}.length < 2)
          return;
        for (final (debut, nom) in suite) {
          out.add(DetectedEntity(
              type: EntityType.nom,
              start: debut,
              end: debut + nom.length,
              value: nom,
              confidence: 0.6));
        }
      }

      var position = 0;
      for (final ligne in text.split('\n')) {
        final suivantes = <int, List<(int, String)>>{};
        var debut = _puce.firstMatch(ligne)!.end;
        final separateurs = [
          for (final s in _separateur.allMatches(ligne, debut))
            (s.start, s.end),
          (ligne.length, ligne.length),
        ];
        var rang = 0;
        for (final (fin, apres) in separateurs) {
          final cellule = ligne.substring(debut, fin);
          final m = forme.firstMatch(cellule);
          if (m != null) {
            final nom = m.group(1)!;
            if (!_etiquettes.contains(nom.toLowerCase())) {
              final dans =
                  identical(forme, devant) ? m.group(0)!.lastIndexOf(nom) : 0;
              suivantes[rang] = (suites.remove(rang) ?? [])
                ..add((position + debut + dans, nom));
            }
          }
          rang++;
          debut = apres;
        }
        suites.values.forEach(vide);
        suites = suivantes;
        position += ligne.length + 1;
      }
      suites.values.forEach(vide);
    }
    out.sort((a, b) => a.start.compareTo(b.start));
    return out;
  }
}
