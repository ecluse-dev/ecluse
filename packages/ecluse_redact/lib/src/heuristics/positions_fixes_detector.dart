import 'package:ecluse_core/ecluse_core.dart';

import 'libelle_champ_detector.dart';

/// Nom désigné par sa **position** dans un format d'échange (P2-1202, mesure
/// `agent/specs/P2-1159.md`) : colonne `nom` d'un `INSERT` SQL, propriété `N:`
/// d'une vCard, champs de personne d'un message HL7 (`PID-5`, `PID-6` et
/// `PID-9`, `NK1-2` et `NK1-30`, médecins de `PV1`), `family`, `given` et nom
/// de la mère d'une ressource FHIR en JSON ou en XML (P2-1256), `display`
/// d'une référence à une personne (P2-1277). Aucun libellé ne touche la
/// valeur : elle sortait en clair.
///
/// Dans un segment `PID` ou une vCard, la place dit à elle seule qu'il s'agit
/// d'une personne : seule la forme de la valeur est jugée, et un patient
/// « Salle » y est masqué. Une colonne `nom` désigne aussi des produits, et une
/// clé `family` seule des polices : la liste des noms de choses de
/// [LibelleChampDetector] s'y applique.
///
/// Règle qui n'AJOUTE que des entités. Chaque lecture est bornée : le temps
/// reste proportionnel à la longueur du texte, même sur une saisie tronquée.
final class PositionsFixesDetector implements EntityDetector {
  const PositionsFixesDetector();

  @override
  EntityType get type => EntityType.nom;

  static final RegExp _insert = RegExp(
    r'(?<![\p{L}\p{N}_])INSERT\s+(?:(?:OR\s+[A-Z]+|IGNORE)\s+)?INTO\s+'
    r'[\p{L}\p{N}_.`"\[\]]{1,120}\s*\(([^()]{1,2000})\)\s*VALUES',
    caseSensitive: false,
    unicode: true,
  );

  /// Les clés que [LibelleChampDetector] tient déjà pour un nom de famille,
  /// sans `name` ni `titulaire`, qu'une table donne aussi à des choses.
  static final RegExp _colonneDeNom = RegExp(
    r'^(?:nom(?:_?(?:de_?|d_?)?(?:famille|usage|naissance))?|patronyme|'
    r'last_?name|surname)$',
  );

  static final RegExp _blanc = RegExp(r'\s');

  /// Au-delà, la ligne de valeurs est abandonnée.
  static const int _maxLigne = 4000;

  static final RegExp _vcard = RegExp(
    r'^[ \t]*N(?:;[^:;\r\n]{1,60}){0,4}:([^\r\n]{1,400})$',
    multiLine: true,
  );

  static final RegExp _segment =
      RegExp(r'^[ \t\x0B]*(PID|NK1|PV1)\|([^\r\n]*)', multiLine: true);

  /// Numéros des champs qui nomment une personne, par segment : le patient, sa
  /// mère et son alias ; le proche et la personne à contacter ; les médecins
  /// traitant, adressant, consultant et admettant.
  static const Map<String, List<int>> _champsDePersonne = {
    'PID': [5, 6, 9],
    'NK1': [2, 30],
    'PV1': [7, 8, 9, 17],
  };

  static final RegExp _family =
      RegExp(r'"family"\s{0,20}:\s{0,20}"([^"\\\r\n]{1,120})"');

  static final RegExp _given = RegExp(
    r'"given"\s{0,20}:\s{0,20}(\[[^\[\]]{0,600}\]|"[^"\\\r\n]{0,120}")',
  );

  static final RegExp _chaine = RegExp(r'"([^"\\\r\n]{1,120})"');

  /// `<family value="…"/>` et `<given value="…"/>` : FHIR en XML.
  static final RegExp _baliseDeNom = RegExp(
    '<(?:f:)?(family|given)\\s{1,20}value\\s{0,20}=\\s{0,20}'
    '(?:"([^"<\\r\\n]{1,120})"|\'([^\'<\\r\\n]{1,120})\')',
  );

  /// Ce qui montre qu'un XML décrit une personne.
  static final RegExp _preuveFhirXml = RegExp(
    r'<(?:f:)?(?:Patient|Practitioner|RelatedPerson|Person|given)[\s>/]'
    r'|hl7\.org/fhir',
  );

  /// Nom de jeune fille de la mère : une extension FHIR, en JSON ou en XML.
  /// La valeur suit l'adresse de l'extension dans le même objet ou la même
  /// balise.
  static final RegExp _nomDeLaMere = RegExp(
    'patient-mothersMaidenName["\']\\s{0,20}'
    '(?:,\\s{0,20}"valueString"\\s{0,20}:\\s{0,20}"'
    '|>\\s{0,200}<(?:f:)?valueString\\s{1,20}value\\s{0,20}=\\s{0,20}["\'])'
    // « d'Arc » : la valeur finit au premier guillemet non suivi d'une lettre.
    '([^"<\\\\\\r\\n]{1,120}?)(?=["\'](?!\\p{L}))',
    unicode: true,
  );

  static final RegExp _display =
      RegExp(r'"display"\s{0,20}:\s{0,20}"([^"\\\r\n]{1,120})"');

  /// Ce que désigne une référence FHIR : « Practitioner/42 » ou `"type"`.
  static final RegExp _cible = RegExp(
    r'"(?:reference"\s{0,20}:\s{0,20}"(?:[^"\r\n]{0,200}/)?([A-Za-z]{3,40})/'
    r'|type"\s{0,20}:\s{0,20}"([A-Z][A-Za-z]{2,40})")',
  );

  static const Set<String> _ciblesPersonnes = {
    'Patient', 'Practitioner', 'RelatedPerson', 'Person', //
  };

  /// Attributs qui ne désignent guère qu'une personne : sans référence, la
  /// valeur est jugée comme une donnée.
  static const Set<String> _rolesSeulsDePersonne = {
    'generalPractitioner', 'requester', 'practitioner', 'patient', //
    'informationSource', 'asserter', 'recorder',
  };

  static final RegExp _role =
      RegExp(r'"([A-Za-z]{3,40})"\s{0,20}:\s{0,20}(?:\[\s{0,20})?$');

  /// Le même en XML : l'attribut, puis des balises qui se ferment seules, puis
  /// `<display value="…"/>`.
  static final RegExp _displayXml = RegExp(
    r'<(?:f:)?(generalPractitioner|requester|practitioner|patient|recorder'
    r'|informationSource|asserter|subject|performer|individual|author)'
    r'\s{0,20}>((?:(?!</)[\s\S]){0,300}?)'
    r'<(?:f:)?display\s{1,20}value\s{0,20}=\s{0,20}"([^"<\r\n]{1,120})"',
  );

  static final RegExp _cibleXml = RegExp(
    r'<(?:f:)?(?:reference\s{1,20}value="(?:[^"\r\n]{0,200}/)?([A-Za-z]{3,40})/'
    r'|type\s{1,20}value="([A-Z][A-Za-z]{2,40})")',
  );

  /// Civilité ou titre en tête d'un `display` : le nom commence après.
  static final RegExp _titre = RegExp(
    r'^\s{0,5}(?:(?:Dr|Pr|Mr)\.?|Docteur|Professeur|M\.|Mme|Mlle|Monsieur'
    r'|Madame)\s{1,5}',
  );

  /// Entités d'un XML : « d&apos;Arc », « &#233; ».
  static final RegExp _entite =
      RegExp(r'&(?:apos|#([0-9]{2,5})|#x([0-9A-Fa-f]{2,4}));');

  /// Ce qui montre que le JSON décrit une personne.
  static final RegExp _preuveFhir = RegExp(r'"(?:resourceType|given)"\s*:');

  /// Objet dont la clé `family` n'est pas un nom de famille.
  static final RegExp _objetDeChose = RegExp(
    r'"(?:font|police|typeface|device|os|browser|userAgent|product|model)"'
    r'\s*:\s*\{[^{}]*$',
    caseSensitive: false,
  );

  static const Set<String> _famillesDeChoses = {
    'arial', 'helvetica', 'inter', 'roboto', 'verdana', 'georgia', 'times', //
    'courier', 'calibri', 'cambria', 'tahoma', 'garamond', 'futura', 'lato', //
    'montserrat', 'poppins', 'ubuntu', 'consolas', 'segoe', 'serif', //
    'sans-serif', 'monospace', 'windows', 'linux', 'android', 'mac', 'ios', //
    'intel', 'iphone',
  };

  static final RegExp _formeDeNom =
      RegExp(r"^\p{L}[\p{L}\p{M}'’ .-]*[\p{L}\p{M}.]$", unicode: true);

  static const Set<String> _vides = {
    'null', 'none', 'unknown', 'inconnu', 'inconnue', 'anonyme', 'na', 'nc', //
    'nr', 'test',
  };

  @override
  List<DetectedEntity> detect(String text) {
    final empans = <(int, int)>[];
    _sql(text, empans);
    _vcards(text, empans);
    _hl7(text, empans);
    _fhir(text, empans);
    _fhirXml(text, empans);
    _displays(text, empans);
    empans.sort((a, b) => a.$1 - b.$1);
    final out = <DetectedEntity>[];
    var fin = 0;
    for (final (d, f) in empans) {
      if (d < fin) continue;
      out.add(DetectedEntity(
        type: EntityType.nom,
        start: d,
        end: f,
        value: text.substring(d, f),
        confidence: 0.6,
      ));
      fin = f;
    }
    return out;
  }

  /// La position prouve la personne : seule la forme de `[d, f)` est jugée.
  void _personne(String text, int d, int f, List<(int, int)> out) {
    while (d < f && _blanc.hasMatch(text[d])) {
      d++;
    }
    while (f > d && _blanc.hasMatch(text[f - 1])) {
      f--;
    }
    if (f - d < 2 || f - d > 120) return;
    final valeur = text.substring(d, f).replaceAllMapped(_entite, _decodee);
    if (!_formeDeNom.hasMatch(valeur)) return;
    if (_vides.contains(valeur.toLowerCase())) return;
    out.add((d, f));
  }

  static String _decodee(Match m) {
    final dix = m.group(1);
    final seize = m.group(2);
    if (dix != null) return String.fromCharCode(int.parse(dix));
    if (seize != null) {
      return String.fromCharCode(int.parse(seize, radix: 16));
    }
    return "'";
  }

  /// Le `display` `[d, f)` d'une référence à une personne : titre et précision
  /// entre parenthèses écartés, « Nom, Prénom » jugé en deux fois.
  void _affiche(String text, int d, int f, List<(int, int)> out) {
    var valeur = text.substring(d, f);
    final titre = _titre.firstMatch(valeur);
    if (titre != null) {
      d += titre.end;
      valeur = valeur.substring(titre.end);
    }
    final parenthese = valeur.indexOf(' (');
    if (parenthese >= 0) valeur = valeur.substring(0, parenthese);
    for (final partie in valeur.split(',')) {
      _personne(text, d, d + partie.length, out);
      d += partie.length + 1;
    }
  }

  /// La cible dit si la référence désigne une personne ; `null` sans cible.
  static bool? _vers(RegExpMatch? cible) => cible == null
      ? null
      : _ciblesPersonnes.contains(cible.group(1) ?? cible.group(2));

  void _displays(String text, List<(int, int)> out) {
    for (final m in _display.allMatches(text)) {
      final valeur = m.group(1)!;
      final d = m.end - 1 - valeur.length;
      // L'objet qui porte le `display`, lu à 400 caractères au plus.
      final avant = text.substring(m.start > 400 ? m.start - 400 : 0, m.start);
      final ouvre = avant.lastIndexOf('{');
      if (ouvre < 0 || avant.indexOf('}', ouvre) >= 0) continue;
      var apres = text.substring(
          m.end, m.end + 400 < text.length ? m.end + 400 : text.length);
      final ferme = apres.indexOf('}');
      if (ferme >= 0) apres = apres.substring(0, ferme);
      final vers = _vers(_cible.firstMatch('${avant.substring(ouvre)}$apres'));
      if (vers ?? false) {
        _affiche(text, d, d + valeur.length, out);
      } else if (vers == null) {
        final role = _role.firstMatch(avant.substring(0, ouvre))?.group(1);
        if (_rolesSeulsDePersonne.contains(role)) {
          _donnee(text, d, d + valeur.length, out);
        }
      }
    }
    for (final m in _displayXml.allMatches(text)) {
      final valeur = m.group(3)!;
      final d = m.end - 1 - valeur.length;
      final vers = _vers(_cibleXml.firstMatch(m.group(2)!));
      if (vers ?? false) {
        _affiche(text, d, d + valeur.length, out);
      } else if (vers == null && _rolesSeulsDePersonne.contains(m.group(1))) {
        _donnee(text, d, d + valeur.length, out);
      }
    }
  }

  /// La position ne suffit pas : la valeur est jugée comme celle d'une donnée
  /// `<nom>…</nom>`, noms de choses compris.
  void _donnee(String text, int d, int f, List<(int, int)> out) {
    if (f - d < 2 || f - d > 120) return;
    const ouvre = '<nom>';
    final lus = const LibelleChampDetector()
        .detect('$ouvre${text.substring(d, f)}</nom>');
    for (final e in lus) {
      out.add((d + e.start - ouvre.length, d + e.end - ouvre.length));
    }
  }

  void _sql(String text, List<(int, int)> out) {
    var lu = 0;
    for (final m in _insert.allMatches(text)) {
      // Un en-tête cité dans une ligne déjà lue n'est pas relu.
      if (m.start < lu) continue;
      final colonnes = m.group(1)!.split(',');
      final noms = <int>{
        for (var i = 0; i < colonnes.length; i++)
          if (_colonneDeNom.hasMatch(
              colonnes[i].replaceAll(RegExp(r'[`"\[\]\s]'), '').toLowerCase()))
            i,
      };
      if (noms.isEmpty) continue;
      var i = m.end;
      while (true) {
        while (i < text.length && _blanc.hasMatch(text[i])) {
          i++;
        }
        if (i >= text.length || text[i] != '(') break;
        final (valeurs, fin) = _ligne(text, i);
        lu = fin;
        if (valeurs == null || valeurs.length != colonnes.length) break;
        for (final c in noms) {
          var (d, f) = valeurs[c];
          while (d < f && _blanc.hasMatch(text[d])) {
            d++;
          }
          while (f > d && _blanc.hasMatch(text[f - 1])) {
            f--;
          }
          // `N'…'` de SQL Server.
          if (f - d > 2 && text[d] == 'N' && text[d + 1] == "'") d++;
          if (f - d < 3 || (text[d] != "'" && text[d] != '"')) continue;
          if (text[f - 1] != text[d]) continue;
          _donnee(text, d + 1, f - 1, out);
        }
        i = fin;
        while (i < text.length && _blanc.hasMatch(text[i])) {
          i++;
        }
        if (i >= text.length || text[i] != ',') break;
        i++;
      }
    }
  }

  /// Les valeurs de la ligne qui s'ouvre en [debut], et la position qui la
  /// suit. `null` si elle ne se ferme pas avant [_maxLigne] caractères.
  (List<(int, int)>?, int) _ligne(String text, int debut) {
    final max =
        debut + _maxLigne < text.length ? debut + _maxLigne : text.length;
    final valeurs = <(int, int)>[];
    var profondeur = 0;
    var depart = debut + 1;
    String? guillemet;
    for (var i = debut; i < max; i++) {
      final c = text[i];
      if (guillemet != null) {
        if (c == r'\') {
          i++;
        } else if (c == guillemet) {
          if (i + 1 < max && text[i + 1] == guillemet) {
            i++;
          } else {
            guillemet = null;
          }
        }
      } else if (c == "'" || c == '"') {
        guillemet = c;
      } else if (c == '(') {
        profondeur++;
      } else if (c == ')') {
        if (--profondeur == 0) {
          valeurs.add((depart, i));
          return (valeurs, i + 1);
        }
      } else if (c == ',' && profondeur == 1) {
        valeurs.add((depart, i));
        depart = i + 1;
      }
    }
    return (null, max);
  }

  void _vcards(String text, List<(int, int)> out) {
    final carte = text.contains('BEGIN:VCARD');
    for (final m in _vcard.allMatches(text)) {
      final valeur = m.group(1)!;
      final composants = valeur.split(';');
      // Hors d'une carte entière, « N: oui ; non » n'est pas une vCard : il
      // faut les cinq composants du format.
      if (composants.length < (carte ? 2 : 5)) continue;
      var d = m.end - valeur.length;
      for (var i = 0; i < composants.length && i < 3; i++) {
        _personne(text, d, d + composants[i].length, out);
        d += composants[i].length + 1;
      }
    }
  }

  void _hl7(String text, List<(int, int)> out) {
    for (final m in _segment.allMatches(text)) {
      final segment = m.group(1)!;
      final reste = m.group(2)!;
      // `PID|` est le champ 0 : le premier du reste est le champ 1.
      final champs = reste.split('|');
      var d = m.end - reste.length;
      for (var n = 1; n <= champs.length; n++) {
        final champ = champs[n - 1];
        // `PID-9` (alias) suit le sexe : un champ mal compté y met autre chose.
        // Sans « ^ », il reste lisible.
        final alias = segment == 'PID' && n == 9 && !champ.contains('^');
        if (!alias && _champsDePersonne[segment]!.contains(n)) {
          // Un médecin (`PV1`) est précédé de son identifiant : un composant
          // de plus. Un identifiant chiffré n'a pas la forme d'un nom.
          _champ(text, champ, d, segment == 'PV1' ? 4 : 3, out);
        }
        d += champ.length + 1;
      }
    }
  }

  /// Les [combien] premiers composants de chaque répétition du champ.
  void _champ(
    String text,
    String champ,
    int d,
    int combien,
    List<(int, int)> out,
  ) {
    for (final repetition in champ.split('~')) {
      var c = d;
      final composants = repetition.split('^');
      // Un médecin (`PV1`, quatre composants) sans « ^ » n'est qu'un
      // identifiant : un code de service écrit là reste lisible.
      final seul = combien == 4 && composants.length == 1;
      for (var i = 0; !seul && i < composants.length && i < combien; i++) {
        var s = c;
        for (final sous in composants[i].split('&')) {
          _personne(text, s, s + sous.length, out);
          s += sous.length + 1;
        }
        c += composants[i].length + 1;
      }
      d += repetition.length + 1;
    }
  }

  void _fhirXml(String text, List<(int, int)> out) {
    final preuve = _preuveFhirXml.hasMatch(text);
    for (final m in _baliseDeNom.allMatches(text)) {
      final valeur = m.group(2) ?? m.group(3)!;
      final d = m.end - 1 - valeur.length;
      if (preuve) {
        _personne(text, d, d + valeur.length, out);
      } else if (m.group(1) == 'family' &&
          !_famillesDeChoses.contains(valeur.toLowerCase())) {
        _donnee(text, d, d + valeur.length, out);
      }
    }
    for (final m in _nomDeLaMere.allMatches(text)) {
      _personne(text, m.end - m.group(1)!.length, m.end, out);
    }
  }

  void _fhir(String text, List<(int, int)> out) {
    final preuve = _preuveFhir.hasMatch(text);
    for (final m in _family.allMatches(text)) {
      final valeur = m.group(1)!;
      final d = m.end - 1 - valeur.length;
      if (preuve) {
        _personne(text, d, d + valeur.length, out);
        continue;
      }
      if (_famillesDeChoses.contains(valeur.toLowerCase())) continue;
      final avant = m.start > 200 ? m.start - 200 : 0;
      if (_objetDeChose.hasMatch(text.substring(avant, m.start))) continue;
      _donnee(text, d, d + valeur.length, out);
    }
    // « given » est aussi un mot de scénario de test : il faut un « family » ou
    // un « resourceType » à côté.
    if (!text.contains('"resourceType"') && !_family.hasMatch(text)) return;
    for (final m in _given.allMatches(text)) {
      final liste = m.group(1)!;
      final d = m.end - liste.length;
      for (final c in _chaine.allMatches(liste)) {
        _personne(text, d + c.start + 1, d + c.end - 1, out);
      }
    }
  }
}
