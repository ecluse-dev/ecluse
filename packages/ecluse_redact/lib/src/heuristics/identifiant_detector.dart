import 'package:ecluse_core/ecluse_core.dart';

/// Détecteur d'identifiants étiquetés (P2-57), un type par catégorie (P2-59) : numéro de dossier, de patient,
/// d'adhérent, d'allocataire ou de contrat, IPP/IEP, passeport, CNI, permis de
/// conduire, plaque d'immatriculation, adresse IP.
///
/// Ces valeurs n'ont aucune structure vérifiable (pas de clé de contrôle) : la
/// seule garantie est l'**étiquette** qui les annonce, d'où une confiance
/// modérée (0.7) et une valeur qui doit en plus ressembler à un identifiant
/// (au moins 5 chiffres, ou 3 chiffres et une lettre sur 6 caractères). « Dossier
/// n° 12 », « Passeport 2024 » ou « IPP : à renseigner » ne sont jamais masqués.
/// Exceptions à l'étiquette, assez spécifiques seules : la plaque au format SIV
/// (`AB-123-CD`, sans les lettres I, O, U), et depuis P2-1012 (type `reseau`)
/// l'adresse IPv4, l'adresse IPv6 et le couple latitude, longitude.
final class IdentifiantDetector implements EntityDetector {
  const IdentifiantDetector();

  @override
  EntityType get type => EntityType.identifiant;

  static const String _h = '[ \\t\\u00A0\\u202F]';

  /// Mot « numéro » facultatif entre l'étiquette et la valeur.
  static const String _numero = '(?:(?:n[°º]|no\\.?|num\\.?|numéro)$_h*)?';

  /// Étiquettes qui annoncent un identifiant de personne ou de véhicule.
  static const String _etiquettes = '(?:'
      '\\b(?:IPP|IEP)\\b'
      '|\\bdossier(?:$_h+[A-Za-zÀ-ÿ]{2,12})?$_h*(?:n[°º]|no\\.?|numéro)'
      '|(?:n[°º]|no\\.?|num\\.?|numéro)$_h*(?:de$_h+|d[\'’])?'
      '(?:dossier|patient(?:e)?|adhérent(?:e)?|allocataire|contrat|police|'
      'sociétaire|client(?:e)?|passeport|carte|r[ée]sident(?:e)?|usag(?:er|ère))'
      '(?:$_h+[A-Za-zÀ-ÿ]{2,8})?'
      '|\\badhérent(?:e)?$_h*(?:n[°º]|no\\.?|numéro)'
      // « Plan d'aide n° PA-2026-0042 » (P2-80).
      "|\\bplan$_h+d['\u2019]aide$_h*(?:n[°º]|no\\.?|numéro)"
      '|\\b(?:passeport|CNI|permis$_h+de$_h+conduire|'
      'carte$_h+(?:nationale$_h+)?d[\'’]identité)'
      '|\\b(?:immatriculation|plaque(?:$_h+d[\'’]immatriculation)?)'
      ')';

  /// « dossier » suivi directement d'une valeur, sans « n° » (P2-80) : « dossier
  /// 4900123456 », « dossier APA 2026/0412 », « Référence dossier : AB-2026-00412 ».
  /// Plus strict que l'étiquette avec « n° » : au moins six chiffres, et jamais une
  /// date ni un mois d'année (« dossier du 12/03/2026 », « dossier 2024-04 »).
  static final RegExp _dossierNu = RegExp(
    '\\bdossier(?:$_h+[A-Za-zÀ-ÿ]{2,12})?$_h*:?$_h*'
    '([A-Za-z0-9][A-Za-z0-9/._-]{4,24})',
    caseSensitive: false,
  );

  static final RegExp _formeDeDate = RegExp(
    r'^(?:\d{1,2}[/.-]\d{1,2}[/.-]\d{2,4}|\d{4}[/.-]\d{1,2}(?:[/.-]\d{1,2})?)$',
  );

  static final RegExp _etiquette = RegExp(
    '$_etiquettes$_h*(?:[:=\\u001F]$_h*)?$_numero(?:[:=\\u001F]$_h*)?'
    '([A-Za-z0-9][A-Za-z0-9/._-]{2,24})',
    caseSensitive: false,
  );

  /// Plaque au format SIV, étiquetée ou non.
  static final RegExp _plaque = RegExp(
    r'(?<![A-Za-z0-9-])[A-HJ-NP-TV-Z]{2}-[0-9]{3}-[A-HJ-NP-TV-Z]{2}'
    r'(?![A-Za-z0-9-])',
  );

  /// Ancienne plaque « 1234 AB 56 » (P2-1117), **seulement** derrière son
  /// libellé : sans lui, la forme est celle d'une référence quelconque. Le
  /// groupe 1 est la plaque ; les deux séparateurs sont les mêmes.
  static final RegExp _anciennePlaque = RegExp(
    '(?<![A-Za-zÀ-ÿ])(?:immatriculation|immatriculée?'
    '|plaque(?:$_h+d[\'’]immatriculation)?)(?![A-Za-zÀ-ÿ])'
    '(?:$_h+sous$_h+le$_h+(?:numéro|n[°º]))?'
    '(?:$_h+est(?![A-Za-zÀ-ÿ]))?'
    '$_h*(?:[:=\\u001F]$_h*)?$_numero'
    r'([0-9]{1,4}([ \u00A0\u202F-]?)[A-Za-z]{1,3}\2(?:2[ABab]|97[0-9]|[0-9]{2}))'
    r'(?![A-Za-zÀ-ÿ0-9])',
    caseSensitive: false,
  );

  /// Des lettres minuscules dans la plaque : une mesure (« 1200 mm 75 »).
  static final RegExp _uneMinuscule = RegExp('[a-z]');

  static final RegExp _contexteDeLot = RegExp(
    r'(?:lot|s[ée]rie|r[ée]f[ée]rence|r[ée]f|catalogue|mod[èe]le|article|code)'
    r'[ \t.:°n]*$',
    caseSensitive: false,
  );

  /// Adresse IPv4 derrière « IP » / « adresse IP ».
  static final RegExp _ip = RegExp(
    '\\b(?:adresse$_h+)?IP$_h*[:=]?$_h*'
    r'((?:[0-9]{1,3}\.){3}[0-9]{1,3})(?![0-9.]*[0-9])',
    caseSensitive: false,
  );

  /// Identifiant de compte (P2-1013) : client, salarié, utilisateur, et depuis
  /// P2-1058 personne soignée ou accompagnée. Le libellé
  /// désigne la valeur, lettres et tirets compris, en prose, en `clé=valeur`,
  /// en JSON ou en XML. Le groupe 1 est le libellé qui admet une valeur sans
  /// chiffre (« login », « nom d'utilisateur »), le 2 un séparateur explicite,
  /// le 3 la valeur.
  static final RegExp _compte = RegExp(
    '(?<![A-Za-zÀ-ÿ0-9])(?:'
    '(login|nom$_h+(?:d[\'’]$_h*)?utilisateur)'
    // « ID client », « ID de l’employé », « IdCollaborateur » (P2-1050).
    '|ID(?:\\.$_h*|$_h+|_|-)?$_article$_qualite'
    // « client ID », « employee_id », « Employé(e)-ID ».
    '|$_qualite(?:_|-|$_h)?ID'
    '|matricule(?:$_h+$_qualite)?'
    '|identifiant(?:(?:$_h+|_|-)$_article$_qualite|$_h+(?:interne|'
    'de$_h+connexion))?'
    // « user » seul seulement devant un séparateur : « user story » est de la
    // prose, et `<user login="x">` doit rester lu par son attribut.
    '|user(?=["\']?$_h*[:=>\\u001F])'
    ')(?![A-Za-zÀ-ÿ])'
    // « l’ID client est X12345 » (P2-1058). Ce n'est pas un séparateur
    // explicite : « login est oublié » ne change pas.
    '(?:$_h+est(?![A-Za-zÀ-ÿ]))?'
    // Séparateur : `:`, `=`, cellule, fin de balise XML (guillemets de JSON
    // ou d'attribut compris), ou à défaut une espace.
    '(?:(["\']?$_h*[:=>\\u001F]$_h*["\']?)|$_h+)'
    '(?:(?:n[°º]|no\\.|numéro)$_h*:?$_h*)?'
    '([A-Za-z0-9À-ÖØ-öø-ÿ][A-Za-z0-9À-ÖØ-öø-ÿ._@\\\\/-]{2,39})',
    caseSensitive: false,
  );

  /// P2-1798 : une ligne « Matricule ; 48213 » ou « | Matricule | 48213 | »
  /// seule. [_compte] ne prend ni « ; » ni « | » pour un séparateur, car en
  /// prose ils ne lient rien : ici la ligne entière doit être le libellé et sa
  /// valeur. Le groupe 1 est la valeur, qui doit porter un chiffre : « Matricule
  /// ; Service » reste un en-tête.
  static final RegExp _ligneMatricule = RegExp(
    '^$_h*(?:\\|$_h*)?(?:(?:n[°º]|numéro|num\\.?)$_h*(?:de$_h+)?)?'
    'matricule(?:$_h+$_qualite)?$_h*[;|]$_h*'
    r'([A-Za-z0-9][A-Za-z0-9._/-]{2,39})'
    '$_h*(?:[;|]$_h*)?\\r?\$',
    caseSensitive: false,
    multiLine: true,
  );

  /// P2-1015 : compte bancaire étranger ou numéro de routage, **seulement**
  /// derrière un libellé de cette liste fermée. « compte » seul n'en est pas un
  /// (« compte 606100 » est une écriture comptable). Le groupe 1 est la valeur.
  static const String _libelleCompte = '(?:BBAN'
      '|(?:numéro|num\\.?|n[°º]|no\\.?)$_h*(?:(?:de|du)$_h+)?compte'
      '(?:$_h+(?:bancaire|client|courant)(?![A-Za-zÀ-ÿ])){0,2}'
      '|compte$_h+(?:bancaire(?:$_h*(?:n[°º]|no\\.|numéro))?'
      '|n[°º]|no\\.|numéro)'
      '|account(?:(?:$_h|[_-])*(?:number|num\\.?|no\\.?|nr\\.?|#))?'
      '|routing(?:(?:$_h|[_-])*(?:number|no\\.?|#))?'
      '|(?:(?:numéro|n[°º]|code)$_h*(?:de$_h+)?)?routage'
      '|ABA(?:$_h+routing)?(?:$_h+(?:number|no\\.?|#))?'
      ')';

  static const String
      _valeurCompte = // Un code de pays ou de banque, puis des groupes de chiffres.
      '(?:[A-Za-z]{2}$_h?)?[A-Za-z0-9]{0,30}?[0-9][A-Za-z0-9]{0,30}'
      // Des groupes de quatre qui se suivent sont tous du compte : « 0041 7265
      // 8394 euros » ne laisse pas « 8394 » en clair.
      '(?:(?:[.\\-/]|$_h(?:(?<=[0-9]{4}.)(?=[0-9]{4}(?![0-9]|[.,/\\-][0-9]))'
      '|(?!$_pasUnGroupe)))[A-Za-z]{0,2}[0-9]{2,30}'
      '[A-Za-z0-9]{0,8}){0,10}';

  static final RegExp _compteBancaire = RegExp(
    '(?<![A-Za-zÀ-ÿ0-9])$_libelleCompte'
    '(?![A-Za-zÀ-ÿ])'
    // Précision entre parenthèses (« (BBAN) », « (RIB) »), séparateur, une fin
    // de ligne au plus, guillemet ouvrant, « n° ».
    '(?:$_h*\\([^)\\n]{1,20}\\))?'
    '["\']?$_h*(?:(?:est|is)$_h+|[:=>#\\u001F]$_h*)?'
    '(?:\\r?\\n$_h*)?(?:["\'«“]$_h*)?'
    '(?:(?:n[°º]|no\\.|numéro)$_h*:?$_h*)?'
    '($_valeurCompte)',
    caseSensitive: false,
  );

  static final RegExp _motOutil =
      RegExp(r'^(?![A-Z]{2}[ \u00A0\u202F])[A-Za-z]{2}[ \u00A0\u202F]');
  static final RegExp _codePays = RegExp(r'^[A-Za-z]{2}[ \u00A0\u202F]');

  /// Après un blanc, ce qui n'est pas la suite d'un numéro de compte : une
  /// date, une heure, un montant. Mois et devises sont des mots entiers :
  /// « 8394 Maillard » n'est pas un « 8394 mai ».
  static const String _pasUnGroupe = '(?:'
      r'[0-9]{1,2}[/.\-][0-9]{1,2}[/.\-][0-9]{2,4}'
      r'|[0-9]{4}-[0-9]{2}-[0-9]{2}|[0-9]{1,2}/[0-9]|[0-9]{1,2}[h:][0-9]{2}'
      r'|[0-9]+[.,][0-9]{2}(?![0-9.,\-])'
      '|[0-9]{1,4}$_h?(?:€|(?:EUR|euros?)(?![A-Za-zÀ-ÿ]))'
      '|[0-9]{1,2}$_h?(?:janv(?:ier)?|févr(?:ier)?|mars|avr(?:il)?|mai|juin'
      '|juil(?:let)?|août|sept(?:embre)?|oct(?:obre)?|nov(?:embre)?'
      '|déc(?:embre)?)(?![A-Za-zÀ-ÿ]))';

  /// Forme d'un montant ou d'un compte de choses : d'un seul tenant sans zéro
  /// en tête et sept chiffres au plus (un numéro de compte en compte
  /// d'ordinaire huit ou plus, « account 12345678 GBP » reste masqué), ou par
  /// milliers. À zéro de tête ou groupé autrement, jamais un montant.
  static final RegExp _formeDeMontant = RegExp(
    r'^(?:[1-9][0-9]{0,6}|[1-9][0-9]{0,2}(?:[ \u00A0\u202F.][0-9]{3}){1,2})$',
  );

  /// Ce qui, derrière un tel nombre, dit un montant ou un compte de choses :
  /// décimales, devise, « users ».
  static final RegExp _suiteDeMontant = RegExp(
    '(?:[.,][0-9]{1,2}(?![0-9])'
    '|$_h*(?:[€\$£]|(?:EUR|USD|CHF|GBP|euros?|dollars?|users?|utilisateurs?'
    '|packets?|paquets?)(?![A-Za-zÀ-ÿ])))',
    caseSensitive: false,
  );

  /// Une année derrière le nombre : lue comme un montant jusqu'à sept chiffres
  /// seulement, un numéro de compte en compte d'ordinaire huit ou plus.
  static final RegExp _anneeApres = RegExp(
    '$_h+(?:19|20)[0-9]{2}(?![0-9]|[.,/\\-][0-9])',
  );

  static final RegExp _anneeEnQueue =
      RegExp(r'[ \u00A0\u202F](?:19|20)[0-9]{2}$');

  static final RegExp _plageDAnnees =
      RegExp(r'^(?:19|20)[0-9]{2}[/\-](?:19|20)[0-9]{2}$');

  static bool _estUnMontant(String text, int debut, String valeur) {
    if (_plageDAnnees.hasMatch(valeur)) return true;
    // « 100000.50 € » : le point et les décimales sont déjà dans la valeur.
    final decimales = _decimalesAuPoint.firstMatch(valeur);
    if (decimales != null &&
        _formeDeMontant.hasMatch(valeur.substring(0, decimales.start)) &&
        _suiteDeMontant.matchAsPrefix(text, debut + valeur.length) != null) {
      return true;
    }
    // « 125000 2026 » : l'année, lue comme un groupe, est dans la valeur.
    final annee = _anneeEnQueue.firstMatch(valeur);
    if (annee != null) {
      final tete = valeur.substring(0, annee.start);
      if (_formeDeMontant.hasMatch(tete) &&
          _chiffres.allMatches(tete).length <= 7) {
        return true;
      }
    }
    if (!_formeDeMontant.hasMatch(valeur)) return false;
    final fin = debut + valeur.length;
    return _suiteDeMontant.matchAsPrefix(text, fin) != null ||
        (_chiffres.allMatches(valeur).length <= 7 &&
            _anneeApres.matchAsPrefix(text, fin) != null);
  }

  static final RegExp _chiffres = RegExp('[0-9]');
  static final RegExp _decimalesAuPoint = RegExp(r'\.[0-9]{2}$');

  /// Caractères (lettres et chiffres) qu'un numéro de compte compte au plus.
  static const int _compteMax = 30;

  static final RegExp _alnum = RegExp('[A-Za-z0-9]');
  static final RegExp _separateurDeCompte = RegExp(r'[ \u00A0\u202F.\-/]');

  /// IBAN de forme française dont la **longueur** est fausse (un chiffre perdu
  /// ou doublé), derrière « IBAN » : masqué. La bonne longueur relève des
  /// détecteurs d'IBAN. Entre des points, seule une date arrête la lecture :
  /// « 7890.18 » n'est pas un montant.
  static final RegExp _ibanTronque = RegExp(
    '(?<![A-Za-zÀ-ÿ0-9])IBAN(?![A-Za-zÀ-ÿ])$_h*(?:[:=\\u001F]$_h*)?'
    // D'un seul tenant, ou par groupes de quatre et un reste : jamais un blanc
    // derrière la forme compacte, la date qui suit n'en fait pas partie.
    '(FR$_h?[0-9]{2}(?:[A-Z0-9]{10,30}'
    '|(?:(?:(?:$_h|-)(?!$_pasUnGroupe)|\\.(?!$_dateCollee))'
    '(?=[A-Z]{0,3}[0-9])[A-Z0-9]{4}){2,7}'
    '(?:(?:(?:$_h|-)(?!$_pasUnGroupe)|\\.(?!$_dateCollee))'
    '(?=[A-Z]{0,2}[0-9])[A-Z0-9]{1,3}(?![A-Za-z0-9]))?))'
    '(?![A-Za-z0-9])',
    caseSensitive: false,
  );

  static const String _dateCollee =
      r'[0-9]{1,2}[/.\-][0-9]{1,2}[/.\-][0-9]{2,4}';

  static const String _qualite =
      '(?:client|salarié|salarie|utilisateur|employé|employe|agent|usager|'
      'collaborateur|collaboratrice|customer|employee|staff|worker|user|'
      '$_qualiteDeSoin)'
      '(?:\\(e\\)|\\(trice\\)|e(?![A-Za-zÀ-ÿ]))?';

  /// Soin et médico-social (P2-1058) : personne soignée ou accompagnée, son
  /// séjour, son dossier.
  static const String _qualiteDeSoin = '(?:'
      'dossier(?:$_h+|_|-)?(?:du$_h+)?patient|patient|r[ée]sident|'
      'b[ée]n[ée]ficiaire|assur[ée]|adh[ée]rent|s[ée]jour|'
      'personne(?:$_h+|_|-)?accompagn[ée]e)';

  /// Vrai si le libellé porte un mot de [_qualiteDeSoin].
  static final RegExp _libelleDeSoin =
      RegExp(_qualiteDeSoin, caseSensitive: false);

  /// Ce qui suit « ID du séjour » est souvent une date, une heure ou un rang :
  /// la donnée garde alors son type (ou reste lisible). Écarté derrière les
  /// seuls libellés de soin, pour ne rien démasquer derrière les autres.
  static final RegExp _momentOuRang = RegExp(
    r'^(?:\d{1,2}[/.-]\d{1,2}(?:-\d{1,2}[/.-]\d{1,2})?'
    r'|\d{4}-\d{2}-\d{2}T\d{2}.*'
    r'|\d{1,2}[hH](?:\d{2})?(?:-\d{1,2}[hH](?:\d{2})?)?'
    r'|\d{1,3}(?:er|ère|e|ème|eme))$',
    caseSensitive: false,
  );

  /// « de l’ », « du », « de la » entre « ID » et la qualité. « ID de
  /// l’article » ou « de transaction » ne désignent personne : rien.
  static const String _article =
      '(?:(?:de$_h+(?:l[\'’]$_h*|la$_h+)|d[\'’]$_h*|du$_h+))?';

  /// Mots qui, derrière « login : », disent un état et non un identifiant.
  static const Set<String> _pasUnLogin = {
    'impossible', 'oublié', 'oubliée', 'incorrect', 'incorrecte', 'invalide',
    'inconnu', 'inconnue', 'manquant', 'bloqué', 'bloquée', 'perdu', 'erroné',
    'refusé', 'non', 'oui', 'null', 'none', 'vide', 'undefined', 'voir', //
  };

  /// P2-1012 : IPv4 sans « IP » devant. Ni précédée d'une lettre (« v4.19.0.27 »)
  /// ni prise dans une suite pointée plus longue, même quand l'OCR a changé des
  /// chiffres en lettres (« 0o.93.79.66.0o.33 ») : un ou deux signes collés par
  /// un point, avant ou après, sont la suite d'un code.
  static final RegExp _ipNue = RegExp(
    r'(?<![A-Za-zÀ-ÿ0-9])(?<![A-Za-z0-9]{1,2}\.)(?<![0-9][A-Za-z]{1,2}\.)'
    r'(?:[0-9]{1,3}\.){3}[0-9]{1,3}(?![0-9])(?!\.?[A-Za-z]{0,2}\.?[0-9])'
    r'(?!\.[A-Za-z](?![A-Za-zÀ-ÿ0-9]))',
  );

  /// Devant quatre nombres pointés, ces mots disent que ce n'est pas une
  /// adresse : un numéro de version, de chapitre ou d'article. Jusqu'à deux mots
  /// peuvent s'intercaler (« version du logiciel : »), ainsi que les numéros
  /// précédents d'une énumération (« versions 4.19.0.27 et »). Un chiffre seul
  /// (« la version 2 tourne sur … ») rompt le lien.
  static final RegExp _numeroDeTexte = RegExp(
    r'(?<![A-Za-zÀ-ÿ])(?:versions?|ver\.|v\.?|r[ée]visions?|r[ée]v\.|build|'
    r'release|firmware|chapitres?|chap\.|articles?|art\.|sections?|§|'
    r'paragraphes?|points?|annexes?|parties?|titres?|figures?|tableaux?|'
    r'normes?|r[èe]gles?|alin[ée]as?)'
    // Le mot entier : sinon « v » prenait « vers », « via » ou « Verneuil », et
    // l’adresse qui suit restait en clair.
    r'(?![A-Za-zÀ-ÿ])'
    r'(?:[ \t\u00A0\u202F:°º.]*(?:n[°º]|[A-Za-zÀ-ÿ’\x27]{1,12})){0,2}'
    // « version du logiciel est 4.19.0.27 » (P2-1030).
    r'(?:[ \t\u00A0\u202F]+(?:est|était|sera)(?:[ \t\u00A0\u202F]+la)?'
    r'(?![A-Za-zÀ-ÿ]))?'
    r'(?:[ \t\u00A0\u202F:°º,]*(?:[0-9]+(?:\.[0-9]+){2,}|et|ou|à))*'
    // « version=… », « Version : « … » » (P2-1030).
    r'[ \t\u00A0\u202F:°º.,="\x27«“]*$',
    caseSensitive: false,
  );

  /// Annonceurs ajoutés par P2-1030. Plus stricts que [_numeroDeTexte] : collés
  /// au numéro, sans mot intercalé (« le pilote habite au … » reste masqué).
  static final RegExp _annonceurColle = RegExp(
    r'(?<![A-Za-zÀ-ÿ])(?:chrome|rubriques?|crit[èe]res?|exigences?|items?|'
    r'pilote|logiciel(?:[ \t\u00A0\u202F]+en)?|mise[ \t]+[àa][ \t]+niveau)'
    r'(?![A-Za-zÀ-ÿ])[ \t\u00A0\u202F:="\x27«“]*'
    // « Critères 10.11.12.13 et 10.11.12.14 ».
    r'(?:(?:[0-9]+\.){3}[0-9]+[ \t\u00A0\u202F]*(?:,|et|ou|à)'
    r'[ \t\u00A0\u202F]*)*$',
    caseSensitive: false,
  );

  /// Plages des réseaux locaux : jamais un numéro de version derrière un
  /// annonceur de [_annonceurColle]. « 10.x » n'y est pas : c'est aussi un
  /// numéro de critère ou d'item courant.
  static final RegExp _plagePrivee = RegExp(
    r'^(?:192\.168\.|172\.(?:1[6-9]|2[0-9]|3[01])\.)',
  );

  /// Vrai si les quatre nombres pointés qui commencent à [debut] sont un numéro
  /// de version ou de rubrique. Quatre nombres d'un seul chiffre aussi :
  /// numérotation (« 1.2.3.4 »), ou résolveurs publics (« 8.8.8.8 ») qui ne
  /// désignent personne.
  static bool _estUnNumeroDeTexte(String text, int debut, String valeur) {
    if (valeur.split('.').every((o) => o.length == 1)) return true;
    final avant = text.substring(debut > 60 ? debut - 60 : 0, debut);
    return _numeroDeTexte.hasMatch(avant) ||
        (!_plagePrivee.hasMatch(valeur) && _annonceurColle.hasMatch(avant));
  }

  /// Suite maximale de lettres, chiffres, points et deux-points qui contient un
  /// deux-points. Le motif ne part que du début d'une suite : coût linéaire.
  static final RegExp _suiteADeuxPoints = RegExp(
    r'(?<![A-Za-z0-9.:])[A-Za-z0-9.]*:[A-Za-z0-9.:]*',
  );
  static final RegExp _groupeHexa = RegExp(r'^[0-9A-Fa-f]{1,4}$');
  static final RegExp _quatreOctets =
      RegExp(r'^(?:[0-9]{1,3}\.){3}[0-9]{1,3}$');

  /// Vrai si [valeur] est une adresse IPv6 complète (huit groupes) ou abrégée
  /// (un seul « :: », au moins deux groupes écrits et un chiffre ; sans « IP »
  /// devant ([annoncee]), au moins trois groupes, sinon « a1::b2 » passait,
  /// P2-1030). Six groupes (adresse matérielle) et vingt (empreinte) ne passent
  /// pas ; « ::1 » (la machine elle-même) non plus.
  static bool _estUneIpv6(String valeur, {required bool annoncee}) {
    var corps = valeur;
    var attendus = 8;
    final dernier = corps.substring(corps.lastIndexOf(':') + 1);
    if (dernier.contains('.')) {
      if (!_quatreOctets.hasMatch(dernier) ||
          dernier.split('.').any((o) => int.parse(o) > 255)) {
        return false;
      }
      // La forme IPv4 finale vaut deux groupes.
      corps = corps.substring(0, corps.length - dernier.length);
      if (!corps.endsWith('::')) {
        if (corps.isEmpty) return false;
        corps = corps.substring(0, corps.length - 1);
      }
      attendus = 6;
    }
    final moities = corps.split('::');
    if (moities.length > 2) return false;
    final groupes = [
      for (final m in moities)
        if (m.isNotEmpty) ...m.split(':'),
    ];
    if (!groupes.every(_groupeHexa.hasMatch)) return false;
    if (moities.length == 1) return groupes.length == attendus;
    // La forme IPv4 finale compte pour deux groupes écrits.
    final ecrits = groupes.length + (attendus == 6 ? 2 : 0);
    return groupes.length >= (attendus == 8 ? 2 : 1) &&
        ecrits >= (annoncee ? 2 : 3) &&
        groupes.length < attendus &&
        valeur.contains(RegExp('[0-9]'));
  }

  /// Bornes de l'adresse IPv6 dans la suite [suite], ou null. Le libellé collé
  /// (« adresse:2001:db8::1 ») et la ponctuation finale sont écartés.
  static (int, int)? _ipv6Dans(String suite, {required bool annoncee}) {
    var debut = 0;
    var fin = suite.length;
    while (fin > debut &&
        (suite[fin - 1] == '.' ||
            (suite[fin - 1] == ':' &&
                !(fin - 2 >= debut && suite[fin - 2] == ':')))) {
      fin--;
    }
    while (debut < fin) {
      final deuxPoints = suite.indexOf(':', debut);
      if (deuxPoints < 0 || deuxPoints >= fin) return null;
      final tete = suite.substring(debut, deuxPoints);
      if (tete.isEmpty || _groupeHexa.hasMatch(tete)) break;
      debut = deuxPoints + 1;
    }
    // « IPv6::2001… » : le deux-points resté seul en tête appartient au libellé.
    if (debut > 0 &&
        debut + 1 < fin &&
        suite[debut] == ':' &&
        suite[debut + 1] != ':') {
      debut++;
    }
    if (fin - debut > 45) return null;
    // Le libellé peut être resté dans la suite (« IP:fe80::1 »).
    final ip = annoncee || _motIp.hasMatch(suite.substring(0, debut));
    return _estUneIpv6(suite.substring(debut, fin), annoncee: ip)
        ? (debut, fin)
        : null;
  }

  /// « IP », « IPv6 », « ip6 » dans les quelques signes qui précèdent.
  static final RegExp _motIp = RegExp(
    r'(?<![A-Za-z])ip(?:v?6)?(?![A-Za-z0-9])',
    caseSensitive: false,
  );

  // --- Coordonnées GPS (P2-1012) ---------------------------------------------

  /// Nombre à quatre décimales ou plus, au point ou à la virgule, qui n'est pas
  /// la suite d'un autre nombre ou d'un mot.
  static const String _decimal = r'[-+−]?[0-9]{1,3}[.,][0-9]{4,15}';
  static const String _avantNombre = r'(?<![A-Za-z0-9])(?<![0-9][.,])';
  static const String _apresNombre = r'(?![0-9])(?![.,][0-9])';

  /// Latitude puis longitude, séparées par « , », « ; », « / » ou « | », chacune
  /// avec son point cardinal facultatif. L'espace seul ne suffit qu'avec un
  /// point cardinal : sans lui, deux colonnes de mesures passeraient.
  static final RegExp _couple = RegExp(
    // Après la latitude, la virgule suivie d'un chiffre est admise : c'est le
    // séparateur (« 47.2378,6.0241 »).
    '$_avantNombre(?:[NS]$_h?)?($_decimal)(?![0-9])(?![.][0-9])'
    '(?:(?:$_h?°)?(?:$_h?[NS](?![A-Za-z]))?$_h*[,;/|]$_h*|'
    '(?:$_h?°)?$_h?[NS]$_h+|$_h+(?=[EOW]$_h?[0-9]))'
    '(?:[EOW]$_h?)?($_decimal)$_apresNombre'
    '(?:(?:$_h?°)?(?:$_h?[EOW](?![A-Za-z]))?)',
  );

  /// Forme à clés : « "lat":47.2378,"lng":6.0241 », « latitude : …, longitude : … ».
  static final RegExp _coupleACles = RegExp(
    '\\b(?:lat|latitude)\\b["\']?$_h*[:=]$_h*["\']?($_decimal)$_apresNombre'
    '["\']?[ \\t\\r\\n\\u00A0\\u202F,;/|]*["\']?'
    '(?:lon|lng|long|longitude)\\b["\']?$_h*[:=]$_h*["\']?'
    '($_decimal)$_apresNombre',
    caseSensitive: false,
  );

  /// Mots qui disent que deux nombres décimaux sont un lieu (P2-1030). Au-delà
  /// de la liste de la fiche, « domicile », « adresse », « habite », « réside »,
  /// « localisation » et « geo: » : un couple qu'ils annoncent reste masqué.
  static final RegExp _libelleDeLieu = RegExp(
    r'(?<![A-Za-zÀ-ÿ])(?:gps|coordonn[ée]es?|latitude|longitude|positions?|'
    r'lieux?|cartes?|domicile|adresse|habite(?:nt)?|r[ée]side(?:nt)?|'
    r'(?:g[ée]o)?localisation|g[ée]o(?=:))'
    r'(?![A-Za-zÀ-ÿ])',
    caseSensitive: false,
  );

  /// Point cardinal ou degré écrit dans le couple : il se désigne seul.
  static final RegExp _pointCardinal = RegExp('[NSEOW°]');

  static final RegExp _uniteApres = RegExp(
    r'[ \t\u00A0\u202F]*(?:[%‰€$]|(?:[mµμ]g|kg|g|[mcd]?l|[mcdk]?m|mm[oO]l|mol|'
    r'UI|ms|min|h|[km]?Hz|[km]?V|mA|k?W|k?Pa|bar|k?cal|[KMG]o|EUR|USD|CHF|GBP)'
    r'(?![A-Za-zÀ-ÿ’\x27]))',
  );

  /// Vrai si le couple [match] se lit comme un lieu : un libellé devant, un
  /// point cardinal, ou à défaut cinq décimales aux deux nombres sans unité
  /// derrière (sinon « Taux 1.0856, 1.2745 » passait, P2-1030).
  static bool _ditUnLieu(String text, RegExpMatch match) {
    if (_pointCardinal.hasMatch(match.group(0)!)) return true;
    final avant =
        text.substring(match.start > 60 ? match.start - 60 : 0, match.start);
    if (_libelleDeLieu.hasMatch(avant)) return true;
    int decimales(String v) => v.length - v.indexOf(RegExp('[.,]')) - 1;
    return decimales(match.group(1)!) >= 5 &&
        decimales(match.group(2)!) >= 5 &&
        _uniteApres.matchAsPrefix(text, match.end) == null;
  }

  static bool _estUneCoordonnee(String latitude, String longitude) {
    double lire(String v) =>
        double.parse(v.replaceFirst(',', '.').replaceFirst('−', '-'));
    final la = lire(latitude).abs();
    final lo = lire(longitude).abs();
    // Deux valeurs sous 1 : des dosages ou des ratios, pas un domicile.
    return la <= 90 && lo <= 180 && (la >= 1 || lo >= 1);
  }

  /// Adresses IP sans libellé et coordonnées GPS (P2-1012).
  static List<DetectedEntity> _reseauSansLibelle(String text) {
    final trouves = <DetectedEntity>[];
    void retenir(int debut, int fin) => trouves.add(DetectedEntity(
          type: EntityType.reseau,
          start: debut,
          end: fin,
          value: text.substring(debut, fin),
          confidence: 0.7,
        ));
    for (final match in _ipNue.allMatches(text)) {
      final valeur = match.group(0)!;
      if (valeur.split('.').any((o) => int.parse(o) > 255)) continue;
      if (_estUnNumeroDeTexte(text, match.start, valeur)) continue;
      retenir(match.start, match.end);
    }
    for (final match in _suiteADeuxPoints.allMatches(text)) {
      final avant =
          text.substring(match.start > 20 ? match.start - 20 : 0, match.start);
      final bornes =
          _ipv6Dans(match.group(0)!, annoncee: _motIp.hasMatch(avant));
      if (bornes == null) continue;
      retenir(match.start + bornes.$1, match.start + bornes.$2);
    }
    for (final match in _couple.allMatches(text)) {
      if (!_estUneCoordonnee(match.group(1)!, match.group(2)!)) continue;
      if (!_ditUnLieu(text, match)) continue;
      retenir(match.start, match.end);
    }
    for (final match in _coupleACles.allMatches(text)) {
      if (!_estUneCoordonnee(match.group(1)!, match.group(2)!)) continue;
      // Les deux valeurs seulement : les clés restent lisibles.
      final ensemble = match.group(0)!;
      final latitude = match.start + ensemble.indexOf(match.group(1)!);
      retenir(latitude, latitude + match.group(1)!.length);
      retenir(match.end - match.group(2)!.length, match.end);
    }
    return trouves;
  }

  /// Catégorie de l'identifiant d'après son étiquette (P2-59).
  static final RegExp _etiquettePiece = RegExp(
    'passeport|CNI|permis|identité|(?:titre|carte)$_h+de$_h+s[ée]jour',
    caseSensitive: false,
  );
  static final RegExp _etiquetteVehicule =
      RegExp('immatriculation|plaque', caseSensitive: false);

  static EntityType _categorie(String etiquette) {
    if (_etiquettePiece.hasMatch(etiquette)) return EntityType.pieceIdentite;
    if (_etiquetteVehicule.hasMatch(etiquette)) return EntityType.vehicule;
    return EntityType.identifiant;
  }

  /// P2-1018 : libellés longs ou étrangers d'une pièce d'identité (passeport,
  /// permis de conduire, sécurité sociale), liste fermée en français et en
  /// anglais, clés de JSON et de XML comprises.
  static const String _libellePiece = '(?:'
      '(?:numéro|num\\.?|n[°º]|no\\.?)$_h*(?:(?:de$_h+|du$_h+|d[\'’]$_h*)'
      '(?:(?:la|son|sa)$_h+)?)?'
      '(?:passeport|permis$_h+de$_h+conduire|sécurité$_h+sociale|'
      'assurance$_h+(?:sociale|nationale|maladie)|titre$_h+de$_h+séjour|'
      '(?:carte|pièce)$_h+(?:nationale$_h+)?d[\'’]$_h*identité)'
      // P2-1576 : « numéro étranger », « n° d’étranger », clé comprise.
      '|$_libelleEtranger'
      '|passeport|permis$_h+de$_h+conduire|(?:carte|pièce)$_h+d[\'’]identité'
      // P2-1409 : « titre de séjour », « carte de séjour » sans « numéro ».
      '|(?:titre|carte)$_h+de$_h+s[ée]jour'
      '|passport(?:$_joint(?:number|num\\.?|no\\.?|#))?'
      '|(?:driver|driving)(?:[\'’]?s)?$_joint?licen[cs]e'
      '(?:$_joint(?:number|no\\.?|#))?'
      '|(?:social$_joint?(?:security|insurance)|national$_joint?insurance)'
      '(?:$_joint?(?:number|no\\.?|#))?'
      '|SSN|NI$_h+number|national$_h+ID(?:$_h+number)?'
      '|(?:ID|identity)$_h+card$_h+(?:number|no\\.?|#)'
      ')';

  static const String _joint = '(?:$_h|[_-])*';

  static const String _libelleEtranger =
      '(?:num[ée]ro|num\\.?|n[°º]|no\\.?)$_joint(?:d[\'’]$_h*)?[ée]tranger';
  static final RegExp _numeroEtranger =
      RegExp(_libelleEtranger, caseSensitive: false);

  static const String
      _valeurPiece = // Assurance nationale britannique, lettre finale comprise.
      '[A-Za-z]{2}(?:(?:$_h|-)?[0-9]{2}){3}(?:$_h|-)?[A-Za-z](?![A-Za-zÀ-ÿ0-9])'
      // P2-1408 : passeport écrit par groupes, « 24 RT 58317 ». Aucune paire
      // de lettres n'est écartée : « LA » ou « DE » sont aussi des séries. Les
      // deux séparateurs sont exigés, et de même nature : collée d'un côté
      // (« 12 AB34567 8901 »), la forme générale plus bas masque plus loin, et
      // elle doit passer ; mêlée (« 38_NY-46092 », lue « 38 NY-46092 » par une
      // vue sans « _ »), elle retirerait au nom un fragment sans le masquer.
      // Le complément collé au numéro (« -8901 », « /12 ») part avec lui.
      '|[0-9]{2}(?:$_h[A-Za-z]{2}$_h|-[A-Za-z]{2}-)[0-9]{5}(?![A-Za-zÀ-ÿ0-9])'
      '(?:[.\\-/](?=[A-Za-z]{0,2}[0-9])[A-Za-z0-9]{1,20}){0,8}'
      // Autres : des lettres de tête, puis des groupes qui portent des chiffres.
      '|(?:[A-Za-z]{1,3}$_h)?[A-Za-z0-9]{0,20}[0-9][A-Za-z0-9]{0,20}'
      // Un blanc ne prolonge pas un numéro déjà complet : ni neuf signes d'un
      // seul tenant, ni une forme à traits d'union ou à points.
      '(?:(?:[.\\-/]|(?<![A-Za-z0-9]{9})(?<![.\\-/][A-Za-z0-9]{1,7})'
      '$_h(?!$_pasUnGroupe|$_quantite))'
      '(?=[A-Za-z]{0,2}[0-9])[A-Za-z0-9]{1,20}){0,8}';

  /// La valeur est le groupe 1. Entre le libellé et elle : une nationalité, un
  /// séparateur (deux points, virgule, tiret, cellule, balise), « est », « n° »
  /// et une fin de ligne au plus. Des mots quelconques (« du salarié ») ne sont
  /// admis que devant un deux-points ou un signe égal.
  static final RegExp _pieceEtrangere = RegExp(
    '(?<![A-Za-zÀ-ÿ0-9])$_libellePiece(?![A-Za-zÀ-ÿ])'
    '(?:$_h+(?:étrang(?:er|ère)|britannique|américaine?|belge|suisse|'
    'allemande?|italien(?:ne)?|espagnole?|canadien(?:ne)?|marocaine?|'
    'algérien(?:ne)?|tunisien(?:ne)?)(?![A-Za-zÀ-ÿ]))?'
    '(?:(?:$_h+[A-Za-zÀ-ÿ’\'()]{1,14}){1,3}(?=$_h*[:=]))?'
    '(?:$_h+(?:est|is)(?![A-Za-zÀ-ÿ]))?'
    '["\']?$_h*(?:(?:[:=>#,\\u001F]|[–—-](?=$_h))$_h*)?'
    '(?:\\r?\\n$_h*)?(?:["\'«“]$_h*)?'
    // Deux fois au plus : « passeport n° n° 46 AB 27335 » (P2-1408).
    '(?:(?:n[°º]|no\\.|numéro)$_h*:?$_h*){0,2}'
    '($_valeurPiece)',
    caseSensitive: false,
  );

  /// « 123456789 42 ans » : un nombre suivi d'une durée n'est pas un groupe.
  static const String _quantite =
      r'[0-9]{1,3}[ \u00A0\u202F]?(?:ans?|jours?|mois|semaines?|points?)'
      '(?![A-Za-zÀ-ÿ])';

  /// NIR français avec sa clé, lettres lues par OCR comprises : il relève des
  /// détecteurs de NIR, qui en gardent le type, l'avertissement et les bords.
  static final RegExp _nirComplet = RegExp(
    r'^[1-8lI](?:[ \t\u00A0\u202F.\-]?[0-9Oo]{2}){2}'
    r'[ \t\u00A0\u202F.\-]?(?:[0-9Oo]{2}|2[ABab])'
    r'(?:[ \t\u00A0\u202F.\-]?[0-9OolI]{3}){2}'
    r'[ \t\u00A0\u202F.\-]?[0-9Oo]{2}(?![0-9])',
  );

  /// « passport 2024 2025 » : des années seules ne sont pas un numéro.
  static final RegExp _desAnnees = RegExp(
    r'^(?:19|20)[0-9]{2}(?:[ \u00A0\u202F.\-/](?:19|20)[0-9]{2})*$',
  );

  /// Lettres minuscules de tête ou de queue prises pour un code : « de 12345 »,
  /// « … 04 51 a ».
  static final RegExp _motEnTete =
      RegExp(r'^(?![A-Z]{1,3}[ \u00A0\u202F])[A-Za-z]{1,3}[ \u00A0\u202F]');

  /// P2-1115 : numéros de droits et de comptes (permis, mutuelle, CAF, AME,
  /// France Travail, CESU, URSSAF). Liste fermée : le nom de l'organisme seul
  /// (« la CAF a versé ») n'annonce rien, il faut « numéro » ou « n° ».
  static const String _libelleDroit = '(?:'
      '(?:numéro|num\\.?|n[°º]|no\\.?)$_h*'
      '(?:(?:de$_h+|du$_h+|d[\'’]$_h*)(?:(?:la|son|sa)$_h+)?)?'
      '(?:mutuelle|AMC|CAF|AME|CESU|(?:employeur$_h+)?URSSAF|permis'
      '|allocataire$_h+CAF|demandeur$_h+d[\'’]$_h*emploi)'
      '|(?:mutuelle|AMC|CAF|AME|CESU|URSSAF|permis|allocataire(?:$_h+CAF)?'
      '|demandeur$_h+d[\'’]$_h*emploi)$_h*(?:n[°º]|no\\.|numéro)'
      '|permis(?:$_h+de$_h+conduire)?$_h+porte$_h+(?:le$_h+)?(?:numéro|n[°º])'
      '|identifiant$_h+(?:France$_h+Travail|CAF)'
      '|$_virement'
      ')';

  /// « compte » seul est une écriture comptable (P2-1015) : derrière un
  /// virement, sept chiffres au moins sont exigés.
  static const String _virement =
      'virements?$_h+(?:sur|vers)$_h+(?:le|mon|son)$_h+compte';

  static final RegExp _droit = RegExp(
    '(?<![A-Za-zÀ-ÿ0-9])$_libelleDroit(?![A-Za-zÀ-ÿ])'
    '(?:$_h+est(?:$_h+(?:le|la))?(?![A-Za-zÀ-ÿ]))?'
    '["\']?$_h*(?:(?:[:=>#,\\u001F]|[–—-](?=$_h))$_h*)?'
    '(?:\\r?\\n$_h*)?(?:["\'«“]$_h*)?'
    '(?:(?:n[°º]|no\\.|numéro)$_h*:?$_h*)?'
    '($_valeurPiece)',
    caseSensitive: false,
  );

  static final RegExp _debutDeVirement =
      RegExp('^virement', caseSensitive: false);

  /// La valeur lue derrière [libelle] est-elle un numéro de droit ?
  static bool _estUnDroit(
          String text, String libelle, int debut, String valeur) =>
      _estUnePiece(text, debut, valeur) &&
      (!_debutDeVirement.hasMatch(libelle) ||
          _chiffres.allMatches(valeur).length >= 7);

  static List<DetectedEntity> _droits(String text) {
    final trouves = <DetectedEntity>[];
    for (final match in _droit.allMatches(text)) {
      final brut = match.group(1)!;
      final valeur = brut.replaceFirst(_motEnTete, '');
      final debut = match.end - valeur.length;
      final libelle = text.substring(match.start, match.end - brut.length);
      if (!_estUnDroit(text, libelle, debut, valeur)) continue;
      trouves.add(DetectedEntity(
        type: _categorie(libelle),
        start: debut,
        end: match.end,
        value: valeur,
        // Comme les pièces : tout détecteur plus précis garde son type.
        confidence: 0.25,
      ));
    }
    return trouves;
  }

  /// P2-1116 : un numéro de carte d'identité de neuf signes peut ne compter
  /// qu'un ou deux chiffres, sous le seuil de [_ressembleAUnIdentifiant].
  /// Derrière ce seul libellé : neuf signes d'un seul tenant, en capitales, avec
  /// un chiffre au moins.
  static final RegExp _cni = RegExp(
    '(?<![A-Za-zÀ-ÿ0-9])(?:CNI|(?:carte|pièce)$_h+(?:nationale$_h+)?'
    'd[\'’]$_h*identité)(?![A-Za-zÀ-ÿ])'
    '(?:$_h+porte$_h+(?:le$_h+)?(?:numéro|n[°º]))?'
    '(?:$_h+est(?![A-Za-zÀ-ÿ]))?'
    '["\']?$_h*(?:(?:[:=>#,\\u001F]|[–—-](?=$_h))$_h*)?'
    '(?:\\r?\\n$_h*)?(?:["\'«“]$_h*)?'
    '(?:(?:n[°º]|no\\.|numéro)$_h*:?$_h*)?'
    '([A-Za-z0-9]{9})(?![A-Za-zÀ-ÿ0-9])',
    caseSensitive: false,
  );

  /// P2-1433 : « Permis » sans « de conduire » ni « n° », « CNI » et « carte
  /// nationale d'identité » devant douze chiffres ou « est le » restaient en
  /// clair. Le groupe 1 est le mot « permis », le 2 ce qui lie le libellé à la
  /// valeur (vide : « sans rien »), le 3 la valeur, complément compris.
  static final RegExp _pieceNue = RegExp(
    '(?<![A-Za-zÀ-ÿ0-9])(?:(permis(?:$_h+de$_h+conduire)?)|CNI'
    '|(?:carte|pièce)$_h+(?:nationale$_h+)?d[\'’]$_h*identité)'
    '(?![A-Za-zÀ-ÿ])'
    '((?:$_h+est(?:$_h+(?:le|la))?(?![A-Za-zÀ-ÿ]))?'
    '["\']?$_h*(?:(?:[:=#\\u001F]|[–—-](?=$_h))$_h*)?'
    '(?:\\r?\\n$_h*)?(?:["\'«“]$_h*)?'
    '(?:(?:n[°º]|no\\.|numéro)$_h*:?$_h*){0,2})'
    '($_valeurPiece)',
    caseSensitive: false,
  );

  /// « La réforme a permis 150000 visites » : le verbe, pas la pièce.
  static final RegExp _verbePermettre = RegExp(
    '(?<![A-Za-zÀ-ÿ])(?:ai|as|a|avons|avez|ont|avais|avait|avaient|aura|'
    'auront|aurait|auraient|été)$_h+\$',
    caseSensitive: false,
  );

  static final RegExp _lienEcrit = RegExp('[A-Za-z:=#°º\\u001F–—-]');

  static List<DetectedEntity> _piecesNues(String text) {
    final trouves = <DetectedEntity>[];
    for (final match in _pieceNue.allMatches(text)) {
      final valeur = match.group(3)!;
      final debut = match.end - valeur.length;
      if (!_estUnePiece(text, debut, valeur)) continue;
      // Sans rien entre le libellé et le nombre, neuf signes au moins, la
      // longueur la plus courte d'une pièce : « permis 150000 » reste.
      if (!_lienEcrit.hasMatch(match.group(2)!) &&
          _alnum.allMatches(valeur).length < 9) {
        continue;
      }
      if (match.group(1) != null &&
          _verbePermettre.hasMatch(
            text.substring(
                match.start > 12 ? match.start - 12 : 0, match.start),
          )) {
        continue;
      }
      trouves.add(DetectedEntity(
        type: EntityType.pieceIdentite,
        start: debut,
        end: match.end,
        value: valeur,
        // Comme les pièces : tout détecteur plus précis garde son type.
        confidence: 0.25,
      ));
    }
    return trouves;
  }

  static final RegExp _minuscule = RegExp('[a-z]');

  static final RegExp _capitale = RegExp('[A-Z]');

  /// « demande2 » : un mot suivi d'un rang, pas un numéro.
  static final RegExp _motEtRang = RegExp(r'^[a-z]+[0-9]+$');

  static final RegExp _immatriculation =
      RegExp('^immatricul', caseSensitive: false);

  static final RegExp _deuxVoyelles =
      RegExp('[aeiouy][^0-9]*[aeiouy]', caseSensitive: false);

  /// P2-1136 : la casse mêlée est un mot ; tout en minuscules, un numéro n'est
  /// écarté que s'il a la forme d'un mot suivi d'un rang ou d'une année.
  static bool _estUnNumeroDeCni(String valeur) =>
      _chiffres.hasMatch(valeur) &&
      !(_minuscule.hasMatch(valeur) && _capitale.hasMatch(valeur)) &&
      !(_motEtRang.hasMatch(valeur) && _deuxVoyelles.hasMatch(valeur)) &&
      !_motEtAnnee.hasMatch(valeur.toUpperCase());

  /// P2-1136 : quelques mots, et au besoin une parenthèse, entre un libellé et
  /// sa valeur, fermés par un séparateur explicite ou « est ».
  static const String _quelquesMots = '(?:'
      '$_mot{0,8}?(?:$_h|,)*(?:\\([^()\\n\\r\\u001F]{1,40}\\))?'
      '$_mot{0,4}?(?:$_h|,)*[:=\\u001F]'
      '|$_mot{0,7}?$_h+est(?:$_h+(?:le|la))?(?![A-Za-zÀ-ÿ]))';

  static final RegExp _cniEloignee = RegExp(
    '(?<![A-Za-zÀ-ÿ0-9])(?:CNI|(?:carte|pièce)$_h+(?:nationale$_h+)?'
    'd[\'’]$_h*identité)(?![A-Za-zÀ-ÿ])'
    '$_quelquesMots'
    '$_h*(?:(?:n[°º]|no\\.|numéro)$_h*:?$_h*)?'
    '([A-Za-z0-9]{9})(?![A-Za-zÀ-ÿ0-9])',
    caseSensitive: false,
  );

  /// P2-1136 : plaque ancienne ou au format SIV, à quelques mots de son libellé,
  /// en minuscules ou en groupes. Les groupes 1 et 3 sont les séparateurs, le
  /// groupe 2 les lettres d'une plaque ancienne.
  static final RegExp _plaqueEloignee = RegExp(
    '(?<![A-Za-zÀ-ÿ])(?:immatriculation|immatriculée?'
    '|plaque(?:$_h+d[\'’]$_h*immatriculation)?)(?![A-Za-zÀ-ÿ])'
    '(?:$_quelquesMots'
    // Sans séparateur : la valeur collée, ou derrière une commune.
    '|(?:$_h+sous$_h+le$_h+(?:numéro|n[°º]))?'
    '(?:$_h+(?:à|en)$_h+[A-Za-zÀ-ÿ][A-Za-zÀ-ÿ\'’-]{1,30})?)'
    '$_h*$_numero'
    r'((?:(?:[0-9]{1,4}|[1-9][ \u00A0\u202F][0-9]{3})'
    r'([ \u00A0\u202F-]?)([A-Za-z]{1,3})\2(?:2[ABab]|97[0-9]|[0-9]{2})'
    r'|[A-HJ-NP-TV-Z]{2}([ \u00A0\u202F-]?)[0-9]{3}\4[A-HJ-NP-TV-Z]{2}))'
    r'(?![A-Za-zÀ-ÿ0-9])',
    caseSensitive: false,
  );

  /// Lettres minuscules qui disent un mot de la phrase, pas une plaque.
  static const Set<String> _motsPasPlaque = {
    'de', 'à', 'et', 'ou', 'le', 'la', 'au', 'du', 'en', 'un', 'une', 'par', //
    'sur', 'les', 'des', 'ne', 'pas', 'non', 'an', 'ans', 'mai', 'lot',
  };

  /// Unités de mesure, écartées derrière « plaque » seul (une tôle, un mur) :
  /// derrière « immatriculation », la même suite est une plaque.
  static const Set<String> _unitesDePlaque = {
    'x',
    'm',
    'h',
    'mm',
    'cm',
    'km',
    'kg',
    'mg',
    'cl',
    'ml',
    'mn',
  };

  /// « Plaque d'eczéma : 12 mm 30 », « plaque de cuisson : … » (décision 306).
  static final RegExp _plaqueSansVehicule = RegExp(
      'eczéma|psoriasis|dentaire|athérome|érythém|cutané|urticaire|lésion'
      '|cuisson|chauffante|induction|four(?![a-z])|tôle|plâtre|polystyrène',
      caseSensitive: false);

  /// « COVID2019 » : un mot suivi de son année, pas un numéro.
  static final RegExp _motEtAnnee = RegExp(r'^[A-Z]+(?:19|20)[0-9]{2}$');

  static List<DetectedEntity> _pieces(String text) {
    final trouves = <DetectedEntity>[];
    for (final match in _cni.allMatches(text)) {
      final valeur = match.group(1)!;
      if (!_estUnNumeroDeCni(valeur)) continue;
      trouves.add(DetectedEntity(
        type: EntityType.pieceIdentite,
        start: match.end - valeur.length,
        end: match.end,
        value: valeur,
        confidence: 0.25,
      ));
    }
    for (final match in _cniEloignee.allMatches(text)) {
      final valeur = match.group(1)!;
      if (!_estUnNumeroDeCni(valeur)) continue;
      trouves.add(DetectedEntity(
        type: EntityType.pieceIdentite,
        start: match.end - valeur.length,
        end: match.end,
        value: valeur,
        confidence: 0.25,
      ));
    }
    for (final match in _pieceEtrangere.allMatches(text)) {
      final brut = match.group(1)!;
      final valeur = brut.replaceFirst(_motEnTete, '');
      final debut = match.end - brut.length + (brut.length - valeur.length);
      // P2-1576 : dix chiffres derrière « numéro étranger » ne sont pas un
      // montant suivi d'une année, même écrits « 566 506 1976 ».
      final dixChiffres = _chiffres.allMatches(valeur).length == 10 &&
          _numeroEtranger
              .hasMatch(text.substring(match.start, match.end - brut.length));
      if (!_estUnePiece(text, debut, valeur, montantPossible: !dixChiffres)) {
        continue;
      }
      trouves.add(DetectedEntity(
        type: EntityType.pieceIdentite,
        start: debut,
        end: match.end,
        value: valeur,
        // Sous 0,3 : à étendue égale, un NIR (même à clé fausse), un
        // téléphone ou un motif plus précis garde son type.
        confidence: 0.25,
      ));
    }
    return trouves;
  }

  static bool _estUnePiece(String text, int debut, String valeur,
      {bool montantPossible = true}) {
    final longueur = _alnum.allMatches(valeur).length;
    return longueur >= 6 &&
        longueur <= 24 &&
        !_nirComplet.hasMatch(valeur) &&
        _ressembleAUnIdentifiant(valeur) &&
        !_formeDeDate.hasMatch(valeur) &&
        !_desAnnees.hasMatch(valeur) &&
        !(montantPossible && _estUnMontant(text, debut, valeur));
  }

  /// Numéro de compte lu à partir de [brut], qui finit à [fin] ; null s'il n'en
  /// a pas la forme.
  static (int, String)? _compteLu(String text, String brut, int fin) {
    // « account du 12/03/2026 » : un mot de deux lettres n'est un code de pays
    // devant un blanc qu'écrit en capitales.
    var valeur = brut.replaceFirst(_motOutil, '');
    final debut = fin - valeur.length;
    // Au-delà de [_compteMax], les derniers groupes ne sont plus le compte.
    while (_alnum.allMatches(valeur).length > _compteMax &&
        valeur.lastIndexOf(_separateurDeCompte) > 0) {
      valeur = valeur.substring(0, valeur.lastIndexOf(_separateurDeCompte));
    }
    final longueur = _alnum.allMatches(valeur).length;
    if (longueur < 6 ||
        longueur > _compteMax ||
        _formeDeDate.hasMatch(valeur.replaceFirst(_codePays, '')) ||
        RegExp('[0-9]').allMatches(valeur).length < 5 ||
        _estUnMontant(text, debut, valeur)) {
      return null;
    }
    return (debut, valeur);
  }

  // --- Libellé séparé de sa valeur (P2-1078) ---------------------------------

  /// Un mot de l'intervalle, civilité abrégée comprise : « M. » ne finit pas une
  /// phrase. Ni point, ni fin de ligne, ni cellule : on ne change pas de phrase.
  static const String _mot = '(?:(?:$_h|,)+(?:(?:M|MM|Dr|Pr)\\.|'
      '[A-Za-zÀ-ÿ0-9°º]+(?:[-\'’/][A-Za-zÀ-ÿ0-9°º]+)*))';

  /// Huit mots au plus entre le libellé et la valeur, « est le » compris.
  static const String _intervalle = '(?:'
      '$_mot{0,6}?(?:$_h|,)+est$_h+(?:le|la)(?![A-Za-zÀ-ÿ])'
      '|$_mot{0,7}?(?:$_h|,)+est(?![A-Za-zÀ-ÿ])'
      '|$_mot{0,8}?(?:$_h|,)*[:(]'
      ')';

  static const String _personne =
      '(?:client(?:e)?|salarié(?:e)?|salarie|employé(?:e)?)(?![A-Za-zÀ-ÿ])';

  static const String _numeroDePersonne =
      '(?<numero>(?:numéro|num\\.?|n[°º])$_h*(?:de$_h+|d[\'’])?$_personne)';

  static const String _idDePersonne =
      '(?<id>(?:ID|identifiant)(?:$_h+|_|-)$_article$_personne'
      '|$_personne(?:_|-|$_h)ID|matricule(?:$_h+$_personne)?)';

  /// P2-1134 : une précision entre parenthèses, puis un séparateur explicite :
  /// « N° demandeur d'emploi (à rappeler) : … ». Sans séparateur derrière la
  /// parenthèse (« (voir page 12) »), rien n'est lu.
  static const String _intervalleAParenthese = '$_mot{0,4}?(?:$_h|,)*'
      r'\([^()\n\r\u001F]{1,40}\)'
      // Aucun mot derrière la parenthèse : « (ancien), poste : 4512 » est le
      // champ suivant.
      '(?:$_h*[:=\\u001F]'
      '|$_h+est(?:$_h+(?:le|la))?(?![A-Za-zÀ-ÿ]))';

  /// « (effectif total) : 12000 », « (année) : 2024 » : la parenthèse dit que
  /// ce qui suit est un compte, un montant ou une date.
  static final RegExp _parentheseDeCompte = RegExp(
    r'\([^()]*(?<![A-Za-zÀ-ÿ])(?:montant|nombre|effectif|total|ann[ée]e|'
    r'chiffre|capital|p[ée]riode)(?![A-Za-zÀ-ÿ])[^()]*\)',
    caseSensitive: false,
  );

  /// Un libellé, l'intervalle, puis la position d'une valeur de forme [valeur].
  static RegExp _separe(String libelles, String valeur,
          [String intervalle = _intervalle]) =>
      RegExp(
        '(?<![A-Za-zÀ-ÿ0-9])(?:$libelles)(?![A-Za-zÀ-ÿ])'
        '$intervalle'
        '$_h*(?:\\r?\\n$_h*)?(?:["\'«“]$_h*)?'
        '(?:(?:n[°º]|no\\.|numéro)$_h*:?$_h*)?'
        // Sinon l'intervalle s'arrête plus loin : « (délivré à Lure) : X… ».
        '(?=$valeur)',
        caseSensitive: false,
      );

  /// Libellés déjà lus, et « sécurité sociale » seule : ici, neuf chiffres au
  /// moins sont exigés derrière elle.
  static final RegExp _libelleSepare = _separe(
    '(?<piece>$_libellePiece)'
        '|(?<secu>sécurité$_h+sociale)'
        '|(?<compte>$_libelleCompte)'
        '|$_numeroDePersonne'
        '|$_idDePersonne',
    '(?:[A-Za-z]{1,3}$_h?)?[A-Za-z]{0,20}[0-9]',
  );

  /// P2-1087 : derrière un numéro ou un identifiant de personne, la valeur
  /// admise à distance est celle de la lecture directe, « CL-863940 » ou
  /// « RH.44812 » compris. Une passe à part : élargir la forme attendue
  /// ci-dessus arrêterait l'intervalle plus tôt, et laisserait en clair une
  /// valeur lue plus loin. `(?!)` : ces groupes existent mais ne prennent rien.
  static final RegExp _libelleSepareAPrefixe = _separe(
    '(?<piece>(?!))|(?<secu>(?!))|(?<compte>(?!))'
        '|$_numeroDePersonne'
        '|$_idDePersonne',
    '(?:[A-Za-zÀ-ÿ]{0,20}[._@\\\\/-]){1,3}[A-Za-zÀ-ÿ]{0,20}[0-9]',
  );

  /// P2-1115 : les mêmes libellés de droits, à distance. Une passe à part,
  /// pour ne rien changer à la position où s'arrêtent les deux autres.
  static final RegExp _libelleSepareDroit = _separe(
    '(?<piece>(?!))|(?<secu>(?!))|(?<compte>(?!))|(?<numero>(?!))|(?<id>(?!))'
        '|(?<droit>$_libelleDroit)',
    '(?:[A-Za-z]{1,3}$_h?)?[0-9]',
  );

  // --- Restes (P2-1122) ------------------------------------------------------

  static const String _numeroDeCompte =
      '(?:numéro|num\\.?|n[°º])$_h*(?:(?:de|du)$_h+)?compte'
      '(?:$_h+(?:bancaire|client|courant)(?![A-Za-zÀ-ÿ])){0,2}';

  /// Valeur à préfixe : « CL-863940 », « DOS-2026-414348 », « CPT/58751 ».
  static const String _aPrefixe =
      '(?:[A-Za-zÀ-ÿ]{1,20}[._\\\\/-]){1,3}[A-Za-z]{0,20}[0-9]';

  /// « numéro de dossier » et « ID patient » séparés de leur valeur, et
  /// « numéro de compte » quand la valeur porte un préfixe. Trois passes à
  /// part, pour ne pas déplacer l'intervalle des passes ci-dessus : elles ne
  /// font qu'ajouter. La valeur doit ressembler à un identifiant.
  static final RegExp _libelleSepareDeDossier = _separe(
    '$_groupesVides'
        '|(?<numero>(?:numéro|num\\.?|n[°º])$_h*(?:de$_h+)?dossier'
        '|(?:ID|identifiant)(?:$_h+|_|-)patiente?'
        '|patiente?(?:$_h+|_|-)ID)',
    '(?:[A-Za-z]{1,3}$_h?)?[A-Za-z]{0,20}[0-9]',
  );

  static final RegExp _libelleSepareDeDossierAPrefixe = _separe(
    '$_groupesVides'
    '|(?<numero>(?:numéro|num\\.?|n[°º])$_h*(?:de$_h+)?dossier'
    '|(?:ID|identifiant)(?:$_h+|_|-)patiente?'
    '|patiente?(?:$_h+|_|-)ID)',
    _aPrefixe,
  );

  static final RegExp _libelleSepareDeCompteAPrefixe = _separe(
    '$_groupesVides|(?<numero>$_numeroDeCompte)',
    _aPrefixe,
  );

  /// P2-1134 : tous les libellés d'un numéro, quand une parenthèse les sépare
  /// de leur valeur. Une passe à part, qui ne fait qu'ajouter. Les étiquettes
  /// de la lecture directe passent par le groupe `droit`, qui garde leur
  /// catégorie (pièce, véhicule).
  static final RegExp _libelleAParenthese = _separe(
    '(?<piece>$_libellePiece)'
        '|(?<secu>sécurité$_h+sociale)'
        '|(?<compte>$_libelleCompte)'
        '|$_numeroDePersonne'
        '|$_idDePersonne'
        // « ID patient », « numéro de dossier » : comme les passes de dossier.
        '|(?<dossier>(?:numéro|num\\.?|n[°º])$_h*(?:de$_h+)?dossier'
        '|(?:ID|identifiant)(?:$_h+|_|-)patiente?'
        '|patiente?(?:$_h+|_|-)ID)'
        '|(?<droit>$_libelleDroit|$_etiquettes)',
    '(?=[A-Za-z0-9._/-]{0,30}[0-9])',
    _intervalleAParenthese,
  );

  /// [_separes] attend ces groupes ; ils ne prennent rien.
  static const String _groupesVides =
      '(?<piece>(?!))|(?<secu>(?!))|(?<compte>(?!))|(?<id>(?!))';

  /// La même valeur collée à son libellé : « Numéro de compte CL-863940 ».
  static final RegExp _compteAPrefixe = RegExp(
    '(?<![A-Za-zÀ-ÿ0-9])$_numeroDeCompte(?![A-Za-zÀ-ÿ])'
    '$_h*(?:est$_h+(?:le$_h+)?|[:=>#\\u001F]$_h*)?'
    '((?=$_aPrefixe)[A-Za-zÀ-ÿ0-9._\\\\/-]{4,30})',
    caseSensitive: false,
  );

  static final RegExp _pieceIci = RegExp(_valeurPiece, caseSensitive: false);
  static final RegExp _compteIci = RegExp(_valeurCompte, caseSensitive: false);
  static final RegExp _numeroIci = RegExp('[A-Za-z0-9][A-Za-z0-9/._-]{2,24}');
  static final RegExp _idIci =
      RegExp('[A-Za-z0-9À-ÖØ-öø-ÿ][A-Za-z0-9À-ÖØ-öø-ÿ._@\\\\/-]{2,39}');

  /// Ce nombre-là est un montant : « le compte bancaire affiche un solde de : ».
  static final RegExp _motDeMontant = RegExp(
    r'(?<![A-Za-zÀ-ÿ])(?:solde|montant|total|somme|prix|balance|amount)'
    r'(?![A-Za-zÀ-ÿ])',
    caseSensitive: false,
  );

  /// Derrière « compte bancaire » ou « account » sans « numéro » : « le solde
  /// du compte bancaire au 31 décembre : 125000 » reste lisible.
  static bool _estUnSolde(String text, RegExpMatch match) {
    final compte = match.namedGroup('compte')?.toLowerCase();
    if (compte == null ||
        !(compte.startsWith('compte') || compte.startsWith('account'))) {
      return false;
    }
    final debut = match.start > 40 ? match.start - 40 : 0;
    // La phrase du libellé seulement.
    final avant = text.substring(debut, match.start).split(_finDePhrase).last;
    return _motDeMontant.hasMatch('$avant ${match.group(0)}');
  }

  static final RegExp _finDePhrase = RegExp(r'[.!?;\n\u001F]');

  static final RegExp _telephone = RegExp(
    r'^(?:0|33|0033)[1-9](?:[ \u00A0\u202F.\-]?[0-9]{2}){4}$',
  );

  /// Ajoute aux [trouves] les valeurs que quelques mots séparent de leur
  /// libellé, sans rien retirer : ce qui est déjà couvert garde son type.
  static void _separes(
      RegExp libelle, String text, List<DetectedEntity> trouves,
      {bool horsQuantites = false}) {
    // La lecture reprend au signe suivant le début d'un libellé, pas à sa fin :
    // « un solde au compte bancaire, le matricule est 882134 » écarte le premier
    // libellé, et le second, pris dans l'intervalle, doit encore être lu.
    var reprise = 0;
    while (reprise < text.length) {
      final lus = libelle.allMatches(text, reprise).iterator;
      if (!lus.moveNext()) break;
      final match = lus.current;
      reprise = match.start + 1;
      final droit =
          match.groupNames.contains('droit') ? match.namedGroup('droit') : null;
      final forme = droit != null ||
              match.namedGroup('piece') != null ||
              match.namedGroup('secu') != null
          ? _pieceIci
          : match.namedGroup('compte') != null
              ? _compteIci
              : match.groupNames.contains('dossier') &&
                          match.namedGroup('dossier') != null ||
                      match.namedGroup('numero') != null
                  ? _numeroIci
                  : _idIci;
      final lu = forme.matchAsPrefix(text, match.end);
      if (lu == null || _estUnSolde(text, match)) continue;
      if (identical(libelle, _libelleAParenthese) &&
          _parentheseDeCompte.hasMatch(match.group(0)!)) {
        continue;
      }
      var debut = match.end;
      var valeur = lu.group(0)!;
      var type = EntityType.identifiant;
      if (forme == _compteIci) {
        final compte = _compteLu(text, valeur, lu.end);
        if (compte == null) continue;
        (debut, valeur) = compte;
      } else if (forme == _pieceIci) {
        final mot = _motEnTete.firstMatch(valeur)?.end ?? 0;
        debut += mot;
        valeur = valeur.substring(mot);
        if (!(droit == null
                ? _estUnePiece(text, debut, valeur)
                : _estUnDroit(text, droit, debut, valeur)) ||
            (match.namedGroup('secu') != null &&
                _chiffres.allMatches(valeur).length < 9)) {
          continue;
        }
        type = droit == null ? EntityType.pieceIdentite : _categorie(droit);
      } else {
        valeur = valeur.replaceFirst(RegExp(r'[./_@\\-]+$'), '');
        final forte = forme == _numeroIci
            ? _ressembleAUnIdentifiant(valeur)
            : valeur.length >= 3 && _chiffres.hasMatch(valeur);
        if (!forte ||
            _formeDeDate.hasMatch(valeur) ||
            _momentOuRang.hasMatch(valeur) ||
            _suiteDeMontant.matchAsPrefix(text, debut + valeur.length) !=
                null) {
          continue;
        }
      }
      final fin = debut + valeur.length;
      // « manque pour : 12000 personnes » (P2-1122) : un compte de choses.
      if (horsQuantites &&
          valeur.length <= 6 &&
          _queDesChiffres.hasMatch(valeur) &&
          _nombreDAutreChose.matchAsPrefix(text, fin)?.group(1) != null) {
        continue;
      }
      if (_telephone.hasMatch(valeur) ||
          trouves.any((e) => e.start <= debut && e.end >= fin)) {
        continue;
      }
      trouves.add(DetectedEntity(
        type: type,
        start: debut,
        end: fin,
        value: valeur,
        // Comme les pièces : tout détecteur plus précis garde son type.
        confidence: 0.25,
      ));
    }
  }

  // --- Valeurs jointes (P2-1100) --------------------------------------------

  /// « et », « ou », une virgule ou « / », puis la position d'une valeur. La
  /// virgule veut un blanc derrière elle : « 4458123,50 » est une décimale.
  static final RegExp _lienDeValeurs =
      RegExp('(?:$_h+(?:et|ou)$_h+|$_h*,$_h+|$_h*/$_h*)', caseSensitive: false);

  static final RegExp _valeurJointe =
      RegExp(r'[A-Za-z0-9]+(?:[._@\\/-][A-Za-z0-9]+)*');

  /// Derrière un nombre : un code postal et sa commune, ou un compte de
  /// choses (« 450000 personnes »), jamais une seconde valeur.
  /// L'unité est essayée avant la majuscule : « 2500 UI » n'est pas un nom.
  static final RegExp _nombreDAutreChose = RegExp(
    '$_h*(?:($_unites)(?![A-Za-zÀ-ÿ])|[€\\\$£%]|$_h[A-ZÀ-Ý])',
  );

  static const String _unites = '(?:personnes?|habitants|dossiers?|agents|'
      'salariés|patients|résidents|clients|repas|actes|lits|places|feuilles|'
      'exemplaires|factures|pages|pas|points|jours?|heures|minutes|mois|ans|'
      'fois|km|m|cm|mm|kg|g|mg|µg|ml|l|cl|dl|kcal|cal|hPa|UI|ui|cp|k€|M€|kEUR|'
      'euros?|EUR|francs|F|FCFA|CHF|USD|HT|TTC|DOSSIERS|PERSONNES|PATIENTS|'
      'AGENTS|JOURS|HEURES|EUROS|MG|ML|KG|KCAL)';

  static final RegExp _codePostal = RegExp(r'^[0-9]{5}$');

  static final RegExp _queDesChiffres = RegExp(r'^[0-9]+$');

  /// « CL-863940 » et « MAT-75386 » ont la même forme : « A-9 ».
  static String _forme(String valeur) => valeur
      .replaceAll(RegExp('[A-Za-z]+'), 'A')
      .replaceAll(RegExp('[0-9]+'), '9');

  /// [valeur] suit-elle [premiere] dans une même énumération ? Même forme ; un
  /// nombre nu a aussi la même longueur, à un chiffre près, et ne dit ni un
  /// montant, ni une année, ni un code postal, ni un compte de choses.
  static bool _deMemeForme(
      String text, String premiere, String valeur, int fin) {
    if (_forme(premiere) != _forme(valeur) ||
        _chiffres.allMatches(valeur).length < 3 ||
        _formeDeDate.hasMatch(valeur) ||
        _telephone.hasMatch(valeur) ||
        _suiteDeMontant.matchAsPrefix(text, fin) != null) {
      return false;
    }
    // « CL-863940, CHU-100 », « et J-365 » : un sigle, pas une valeur jointe.
    if (_forme(valeur) != '9') {
      return (_chiffres.allMatches(valeur).length -
                  _chiffres.allMatches(premiere).length)
              .abs() <=
          1;
    }
    final autreChose = _nombreDAutreChose.matchAsPrefix(text, fin);
    return valeur.length >= 4 &&
        (valeur.length - premiere.length).abs() <= 1 &&
        !_annee.hasMatch(valeur) &&
        // Une majuscule derrière n'écarte qu'un code postal.
        (autreChose == null ||
            (!_codePostal.hasMatch(valeur) &&
                autreChose.group(1) == null &&
                _majuscule.hasMatch(autreChose[0]!)));
  }

  static final RegExp _annee = RegExp(r'^(?:19|20)[0-9]{2}$');

  static final RegExp _majuscule = RegExp(r'[A-ZÀ-Ý]$');

  /// Ajoute jusqu'à trois valeurs jointes derrière chaque valeur lue, sans rien
  /// retirer : « le numéro de client est CL-863940 et MAT-75386 ».
  static List<DetectedEntity> _jointes(String text, List<DetectedEntity> lues) {
    final sortie = [...lues];
    for (final lue in lues) {
      if (lue.type != EntityType.identifiant &&
          lue.type != EntityType.pieceIdentite) {
        continue;
      }
      var precedente = lue.value;
      var position = lue.end;
      for (var rang = 1; rang < 4; rang++) {
        final lien = _lienDeValeurs.matchAsPrefix(text, position);
        if (lien == null) break;
        final m = _valeurJointe.matchAsPrefix(text, lien.end);
        if (m == null || !_deMemeForme(text, precedente, m[0]!, m.end)) break;
        precedente = m[0]!;
        position = m.end;
        if (!sortie.any((e) => e.start < m.end && m.start < e.end)) {
          sortie.add(DetectedEntity(
            type: lue.type,
            start: m.start,
            end: m.end,
            value: m[0]!,
            // Comme la lecture à distance : un détecteur plus précis l'emporte.
            confidence: 0.25,
          ));
        }
      }
    }
    sortie.sort((a, b) => a.start - b.start);
    return sortie;
  }

  // --- Numéros d'une personne soignée (P2-1174) ------------------------------

  /// Liste **fermée** de la fiche 1 de P2-1148 : « numéro de X » ne masque que
  /// si X désigne une personne soignée. Facture, lit ou lot de vaccin désignent
  /// une chose et restent lisibles. Les accents sont facultatifs et les mots
  /// se joignent par un blanc, « _ », « - » ou rien : ce sont aussi des clés de
  /// données (« numero_de_sejour », « numeroSejour »).
  static const String _libelleDeSoignee =
      '(?:numéro|numero|num\\.?|n[°ºᵒ]|no\\.)'
      '$_joint(?:(?:de|du)$_joint|d[\'’_]?$_joint)?(?:(?:l[\'’]|la$_joint))?'
      '(?:s[ée]jour|venue|admission|hospitalisation'
      '|passage${_joint}aux${_joint}urgences'
      '|pr[ée]l[èe]vement|[ée]chantillon|examen|accession'
      '|anatomo-?pathologie|ordonnance|prescription'
      '|bracelet(?:$_joint(?:d[\'’_]?$_joint)?identification)?'
      '|inclusion|anonymat|donneur|receveur|ALD'
      '|prise${_joint}en${_joint}charge'
      '|bon${_joint}de${_joint}transport'
      '|feuille${_joint}de${_joint}soins'
      // P2-1210 : en colonne de tableau, en clé de données et groupé, ces
      // libellés-là restaient en clair.
      '|dossier(?:${_joint}patient(?:e)?)?|patient(?:e)?|adh[ée]rent(?:e)?'
      '|matricule'
      // P2-1175 : les numéros d'un salarié (fiche 2 de P2-1148).
      '|agent|badge|candidature|stagiaire|int[ée]rimaire|travailleur'
      '|habilitation'
      '|carte$_joint(?:professionnelle|(?:d[\'’_]?$_joint)?acc[èe]s'
      '|de${_joint}cantine)'
      '|bulletin${_joint}de${_joint}paie'
      '|(?:accident|arr[êe]t)$_joint(?:du|de)${_joint}travail'
      '|sanction${_joint}disciplinaire'
      // P2-1176 : un dossier judiciaire, social ou fiscal (fiche 3 de
      // P2-1148).
      '|affaire|r[ée]pertoire${_joint}g[ée]n[ée]ral|parquet|[ée]crou'
      '|aide${_joint}juridictionnelle|tutelle|curatelle|fiscal(?:e)?'
      '|avis$_joint(?:d[\'’_]?$_joint)?imposition|emprunteur|pr[êe]t|sinistre'
      '|bail)(?![A-Za-zÀ-ÿ])';

  /// Groupes de trois chiffres écrits à part (« 123 456 789 »), ou un seul
  /// tenant, lettres de tête comprises (« AB-123456 », « 2026/41234 »).
  static const String _valeurDeSoignee =
      '(?:[0-9]{2,4}(?:$_h[0-9]{3}){1,4}(?![0-9A-Za-z]|[.,/][0-9])'
      '|(?:[A-Z]{1,3}$_h)?[A-Za-z0-9]+(?:[/._-][A-Za-z0-9]+)*)';

  static final RegExp _numeroDeSoignee = RegExp(
    '(?<![A-Za-zÀ-ÿ])$_libelleDeSoignee'
    '["\']?$_h*(?:(?:est$_h|[:=>;|#\\u001F])$_h*)?(?:["\'«“]$_h*)?'
    '(?:(?:n[°º]|no\\.|numéro)$_h*:?$_h*)?'
    '($_valeurDeSoignee)',
    caseSensitive: false,
  );

  /// Une cellule d'en-tête qui n'est que le libellé.
  static final RegExp _enTeteDeSoignee = RegExp(
    '^[ "\'\\u00A0\\u202F]*$_libelleDeSoignee[ "\'\\u00A0\\u202F]*\$',
    caseSensitive: false,
  );

  static final RegExp _valeurSeule =
      RegExp(_valeurDeSoignee, caseSensitive: false);

  static final RegExp _cellule = RegExp(r'[;\t|\u001E\u001F]');

  static void _retenirNumero(
      String text, int debut, String valeur, List<DetectedEntity> trouves) {
    if (!_ressembleAUnIdentifiant(valeur) ||
        _formeDeDate.hasMatch(valeur) ||
        _nirComplet.hasMatch(valeur) ||
        _suiteDeMontant.matchAsPrefix(text, debut + valeur.length) != null) {
      return;
    }
    trouves.add(DetectedEntity(
      type: EntityType.identifiant,
      start: debut,
      end: debut + valeur.length,
      value: valeur,
      // Comme les pièces : un détecteur plus précis garde son type.
      confidence: 0.25,
    ));
  }

  static List<DetectedEntity> _numerosDeSoignee(String text) {
    final trouves = <DetectedEntity>[];
    for (final match in _numeroDeSoignee.allMatches(text)) {
      // « du 12/03/2026 », « de 12345 » : le mot de tête n'est pas un préfixe.
      final valeur = match.group(1)!.replaceFirst(_motEnTete, '');
      _retenirNumero(text, match.end - valeur.length, valeur, trouves);
    }
    // En tableau, le libellé est une colonne : sa valeur est à la même place
    // sur les lignes suivantes, tant qu'elles ont autant de cellules.
    var colonnes = const <int>[];
    var largeur = 0;
    var position = 0;
    for (final ligne in text.split('\n')) {
      final debutDeLigne = position;
      position += ligne.length + 1;
      final separateur = _cellule.hasMatch(ligne) ? _cellule : ',';
      final cellules = ligne.trimRight().split(separateur);
      if (colonnes.isNotEmpty && cellules.length == largeur) {
        var debut = debutDeLigne;
        for (var i = 0; i < cellules.length; i++) {
          final lu = colonnes.contains(i)
              ? _valeurSeule.firstMatch(cellules[i])
              : null;
          if (lu != null) {
            _retenirNumero(text, debut + lu.start, lu.group(0)!, trouves);
          }
          debut += cellules[i].length + 1;
        }
        continue;
      }
      largeur = cellules.length;
      colonnes = [
        for (var i = 0; i < largeur && largeur > 1; i++)
          if (_enTeteDeSoignee.hasMatch(cellules[i])) i,
      ];
    }
    return trouves;
  }

  // --- Contrats et abonnements (P2-1299) --------------------------------------

  static const String _numeroEcrit = '(?:numéro|num\\.?|n[°º]|no\\.)';

  static const String _objetDeContrat = '(?:contrat|bail|locataire|'
      'abonn[ée]e?|abonnement|licence|casier|lecteur|'
      'carte$_h+(?:de$_h+lecteur|d[\'’]$_h*abonn[ée]e?))'
      '(?:$_h+(?:sportive|d[\'’]$_h*assurance))?';

  /// Toujours « numéro » ou « n° », devant ou derrière le mot : « licence 3 »
  /// ou « contrat de 35 h » ne sont pas un libellé. La valeur est le groupe 1.
  static final RegExp _numeroDeContrat = RegExp(
    '(?<![A-Za-zÀ-ÿ0-9])(?:'
    '$_numeroEcrit$_h*'
    '(?:(?:de|du|d[\'’])$_h*(?:(?:mon|ma|son|sa|la|l[\'’])$_h*)?)?'
    '$_objetDeContrat'
    '|$_objetDeContrat$_h*$_numeroEcrit'
    ')(?![A-Za-zÀ-ÿ])'
    '(?:$_h+est(?:$_h+le)?(?![A-Za-zÀ-ÿ]))?'
    '["\']?$_h*(?:[:=#\\u001F]$_h*)?'
    '(?:(?:n[°º]|no\\.|numéro)$_h*:?$_h*)?'
    // Une date ou un montant derrière un blanc ne prolonge pas le numéro.
    '((?:[A-Z]{1,4}[\\-./]?)?[0-9]{1,20}'
    '(?:(?:$_h(?!$_pasUnGroupe)|[.\\-/_])[0-9]{2,20}){0,6})'
    '(?![A-Za-z0-9]|[.,/:][0-9]|$_h?(?:%|€|EUR|euros?|h[0-9]))',
    caseSensitive: false,
  );

  static final RegExp _casier = RegExp('casier', caseSensitive: false);

  /// Cinq chiffres au moins ; trois pour un casier, dont le numéro est court et
  /// peut avoir l'allure d'une année (« N° de casier 2041 »).
  static List<DetectedEntity> _numerosDeContrat(String text) => [
        for (final match in _numeroDeContrat.allMatches(text))
          if (_chiffres.allMatches(match.group(1)!).length >=
                  (_casier.hasMatch(match.group(0)!) ? 3 : 5) &&
              !_formeDeDate.hasMatch(match.group(1)!) &&
              (_casier.hasMatch(match.group(0)!) ||
                  !_desAnnees.hasMatch(match.group(1)!)))
            DetectedEntity(
              type: EntityType.identifiant,
              start: match.end - match.group(1)!.length,
              end: match.end,
              value: match.group(1)!,
              // Comme les pièces : un détecteur plus précis garde son type.
              confidence: 0.25,
            ),
      ];

  // --- Numéros de procédure (P2-1239) ---------------------------------------

  /// Entre le libellé et la valeur : « n° », « : » ou les deux.
  static const String _liaisonDeProcedure =
      '$_h*(?:(?:[Nn][°º]|[Nn]o\\.|[Nn]uméro|NUMÉRO)$_h*)?'
      '(?:[:=#\\u001F]$_h*)?';

  /// Répertoire général : l'année, une barre, le rang, précédés au besoin de la
  /// lettre de section (« F 22/00123 »). Cette forme seule : « RG » suivi d'un
  /// mot reste lisible.
  static final RegExp _numeroRg = RegExp(
    '(?<![A-Za-zÀ-ÿ0-9])(?:[Rr]\\.?[ ]?[Gg]\\.?|[Rr]épertoire$_h+[Gg]énéral)'
    '(?![A-Za-zÀ-ÿ])$_liaisonDeProcedure'
    '((?:[A-Z]$_h?)?(?:[0-9]{2}|20[0-9]{2})/[0-9]{3,6})(?![0-9/])',
  );

  /// Identifiant Portalis : groupes de lettres et de chiffres à traits d'union.
  static final RegExp _numeroPortalis = RegExp(
    '(?<![A-Za-zÀ-ÿ])[Pp](?:ortalis|ORTALIS)(?![A-Za-zÀ-ÿ])'
    '$_liaisonDeProcedure'
    '([A-Z0-9]{2,6}(?:-[A-Z0-9]{1,6}){2,5})(?![A-Za-z0-9])',
  );

  /// Case de l'avocat au palais : « S2389 », « B 456 », « 1234 ». Au singulier,
  /// et jamais devant « % » : « 3 toques », « une toque 100 % coton ».
  static final RegExp _numeroDeToque = RegExp(
    '(?<![A-Za-zÀ-ÿ])[Tt](?:oque|OQUE)(?![A-Za-zÀ-ÿ])$_liaisonDeProcedure'
    '((?:[A-Z]{1,2}$_h?)?[0-9]{2,5})(?![A-Za-z0-9]|[.,/:h][0-9]|$_h?[%€])',
  );

  /// Numéro de police d'assurance, groupé ou non (« BG 6340 004 »). Il faut
  /// « n° », « : » ou un préfixe de lettres : « la police au 17 » reste lisible.
  /// Un groupe suivi d'une devise ou de décimales est un montant.
  static final RegExp _numeroDePolice = RegExp(
    '(?<![A-Za-zÀ-ÿ])[Pp](?:olice|OLICE)(?:$_h+d[\'’]assurance)?'
    '(?![A-Za-zÀ-ÿ])'
    '(?:$_h*(?:(?:[Nn][°º]|[Nn]o\\.|[Nn]uméro|NUMÉRO)$_h*(?:[:=#\\u001F]$_h*)?'
    '|[:=#\\u001F]$_h*)|$_h+(?=[A-Z]{1,4}$_h?[0-9]{3}))'
    '((?:[A-Z]{1,4}[ \\u00A0\\u202F.\\-]?)?[0-9][A-Z0-9]*'
    '(?:[ \\u00A0\\u202F.\\-/][0-9]{2,}'
    '(?![0-9A-Za-z]|[.,/][0-9]|$_h?(?:€|EUR|euros?)))*)',
  );

  /// Référence d'un dossier : « Dossier D40169 », « Dossier n° 24/183 », « N/Réf.
  /// : LS-24183 ». La valeur porte un préfixe de lettres ou deux parties ;
  /// jamais un mot suivi d'une année (« dossier APA 2026 »), ni une norme.
  static final RegExp _referenceDeDossier = RegExp(
    '(?<![A-Za-zÀ-ÿ])(?:[Dd]ossier|DOSSIER|[NV]/$_h?[Rr][ée]f\\.?'
    '|[Rr]éférence$_h+(?:de$_h+|du$_h+)?dossier)'
    '(?![A-Za-zÀ-ÿ])$_liaisonDeProcedure'
    '((?!(?:ISO|NF|EN|CIM|DSM)(?![A-Za-z]))'
    '(?![A-Z]{1,4}$_h(?:19|20)[0-9]{2}(?![0-9]))'
    '[A-Z]{1,4}[ \\u00A0\\u202F\\-./]?[0-9]{4,}(?:[\\-./][A-Z0-9]+)*'
    '|[0-9]{2}[\\-/](?!(?:19|20)[0-9]{2}(?![0-9]))[0-9]{3,6}'
    '(?:[\\-./][A-Z0-9]+)*)(?![A-Za-z0-9])',
  );

  static List<DetectedEntity> _numerosDeProcedure(String text) => [
        for (final motif in [
          _numeroRg,
          _numeroPortalis,
          _numeroDeToque,
          _numeroDePolice,
          _referenceDeDossier,
        ])
          for (final match in motif.allMatches(text))
            if (!_formeDeDate.hasMatch(match.group(1)!))
              DetectedEntity(
                type: EntityType.identifiant,
                start: match.end - match.group(1)!.length,
                end: match.end,
                value: match.group(1)!,
                // Comme les pièces : un détecteur plus précis garde son type.
                confidence: 0.25,
              ),
      ];

  // --- Affaire et dossier au fil d'une phrase (P2-1900) -----------------------

  /// « affaire 24-0153 », « le dossier porte le 24-0153 », « dossier
  /// (24-0153) » (règle D de P2-1846). La forme est fermée : année et numéro,
  /// lettres de tête au besoin, ou six à dix chiffres. Ni date, ni mois
  /// d'année, ni montant, ni deux années qui se suivent.
  static final RegExp _affaireOuDossier = RegExp(
    '(?<![A-Za-zÀ-ÿ])(?:(?:[Aa]ffaire|AFFAIRE)(?![A-Za-zÀ-ÿ])'
    '$_liaisonDeProcedure(?:\\($_h*)?'
    '|(?:[Dd]ossier|DOSSIER)(?:$_h+[A-Z]{2,6})?'
    '(?:$_h+porte$_h+le$_liaisonDeProcedure|$_h*\\($_h*'
    '(?:(?:n[°º]|no\\.|numéro)$_h*)?))'
    r'((?:[A-Z]{1,4}[\-/])?(?:(?:19|20)[0-9]{2}|[0-9]{2})[\-/.][0-9]{3,6}'
    r'(?:[\-/.][A-Z0-9]+)*|[0-9]{6,10})'
    '(?![A-Za-zÀ-ÿ0-9]|[.,/\\-][0-9]|$_h?(?:%|€|EUR|euros?))',
  );

  static final RegExp _moisEtAnnee =
      RegExp(r'^(?:0[1-9]|1[0-2])[\-/.](?:19|20)[0-9]{2}$');

  /// « 2024-2025 » : deux années qui se suivent. « 2027/2031 » est un numéro.
  static bool _estUnExercice(String valeur) =>
      _plageDAnnees.hasMatch(valeur) &&
      int.parse(valeur.substring(valeur.length - 4)) ==
          int.parse(valeur.substring(0, 4)) + 1;

  static List<DetectedEntity> _affairesEtDossiers(String text) => [
        for (final match in _affaireOuDossier.allMatches(text))
          if (!_formeDeDate.hasMatch(match.group(1)!) &&
              !_moisEtAnnee.hasMatch(match.group(1)!) &&
              !_estUnExercice(match.group(1)!))
            DetectedEntity(
              type: EntityType.identifiant,
              start: match.end - match.group(1)!.length,
              end: match.end,
              value: match.group(1)!,
              // Comme les pièces : un détecteur plus précis garde son type.
              confidence: 0.25,
            ),
      ];

  // --- Justice et qualité (P2-1834) -------------------------------------------

  /// Liste **fermée** de libellés de courriers rédigés (mesure P2-1816) : le
  /// libellé seul, liaison comprise. La casse y est libre ; la valeur est lue à
  /// part, par [_valeurDeJustice]. « page 24/77 » ou « loi n° 2002-2 » n'ont
  /// aucun de ces libellés.
  static final RegExp _libelleDeJustice = RegExp(
    '(?<![A-Za-zÀ-ÿ])(?:'
    'r[ée]pertoire$_h+civil'
    '|(?:numéro|num\\.?|n[°º]|no\\.?)$_h*(?:de$_h+(?:la$_h+)?)?minute'
    '|minute$_h*(?:n[°º]|no\\.|numéro)'
    '|(?:r[ée]f[ée]rence|r[ée]f\\.?)$_h*(?:du|de)$_h+dossier'
    '|(?:(?:numéro|num\\.?|n[°º]|no\\.?)$_h*(?:(?:de|du)$_h+)?)?'
    'contrat$_h+de$_h+s[ée]jour'
    '|[ée]v[èée]nement$_h+ind[ée]sirable(?:$_h+grave)?'
    ')(?![A-Za-zÀ-ÿ])'
    '(?:$_h+est(?![A-Za-zÀ-ÿ]))?'
    '$_h*(?:(?:n[°º]|no\\.|numéro)$_h*)?(?:[:=#\\u001F]$_h*)?',
    caseSensitive: false,
  );

  /// Au besoin des lettres de tête (« RC », « CS », « EI », « A »), puis des
  /// chiffres et leurs groupes. Détaché par un blanc, le préfixe est en
  /// capitales (« page 245 » n'en est pas un), hors « rc 22/0193 ». Un groupe
  /// séparé d'un blanc part avec le numéro (« CS 2026 1187 »), sauf une date ou
  /// un montant.
  static final RegExp _valeurDeJustice = RegExp(
    // « CONTRAT DE SÉJOUR DU 12/03/2026 » : « DU » n'est pas un préfixe.
    '(?!(?:DU|DE|AU|LE|LA|EN|ET|OU)(?![A-Za-z]))'
    '(?:[A-Z]{1,8}$_h?|[A-Za-z]{1,8}[\\-./_]|(?:rc|cs|ei)$_h)?'
    '[0-9]+(?:$_h?/$_h?[0-9]+'
    // Des chiffres d'abord : jamais raccourcis devant « bis ».
    '|[\\-._](?:[0-9][A-Z0-9]*|[A-Z]+[0-9]*(?![a-zà-ÿ])'
    '|[a-z](?![A-Za-zÀ-ÿ]))'
    '|$_h(?!$_pasUnGroupe)[0-9]{3,6}(?![0-9A-Za-z]|[.,/][0-9]|$_h?€))*'
    // « 2026-0457bis », « 2451a » : le suffixe collé part avec le numéro.
    '(?:(?:bis|ter|quater|[a-z])(?![A-Za-zÀ-ÿ0-9]))?',
  );

  /// Sans « n° », « contrat de séjour » et « évènement indésirable » sont aussi
  /// des titres (« : 1250 € », « : 180 jours ») : seule la forme d'une référence
  /// est alors lue (« CS-0931-B », « 2026/0457 »).
  static final RegExp _titreDeJustice =
      RegExp('contrat|ind[ée]sirable', caseSensitive: false);
  static final RegExp _annonceDeNumero =
      RegExp(r'n[°º]|no\.|num', caseSensitive: false);
  static final RegExp _formeDeReference = RegExp(
    r'^(?:[A-Za-z]{1,8}[\-./_]|[0-9]{2,4}[\-/])[0-9]{3}',
  );

  static final RegExp _lettresDeTete = RegExp(r'^[A-Za-z]+[^0-9]*');

  static final RegExp _dateEntiere = RegExp(
    r'^(?:\d{1,2}[/.-]\d{1,2}[/.-]\d{2,4}|\d{4}[/.-]\d{1,2}[/.-]\d{1,2})$',
  );

  /// Trois chiffres au moins (« n° 3 » est un rang) ; ni une année seule ni
  /// une date.
  static List<DetectedEntity> _referencesDeJustice(String text) {
    final trouves = <DetectedEntity>[];
    for (final libelle in _libelleDeJustice.allMatches(text)) {
      final lu = _valeurDeJustice.matchAsPrefix(text, libelle.end);
      if (lu == null) continue;
      final valeur = lu.group(0)!;
      final annonce = libelle.group(0)!;
      if (_titreDeJustice.hasMatch(annonce) &&
          !_annonceDeNumero.hasMatch(annonce) &&
          (!_formeDeReference.hasMatch(valeur) ||
              _plageDAnnees.hasMatch(valeur))) {
        continue;
      }
      if (_suiteDeMontant.matchAsPrefix(text, lu.end) != null ||
          _chiffres.allMatches(valeur).length < 3 ||
          _annee.hasMatch(valeur) ||
          // La date se juge sans ses lettres de tête (« LE12/03/2026 »).
          _dateEntiere.hasMatch(valeur.replaceFirst(_lettresDeTete, ''))) {
        continue;
      }
      trouves.add(DetectedEntity(
        type: EntityType.identifiant,
        start: lu.start,
        end: lu.end,
        value: valeur,
        // Comme les pièces : un détecteur plus précis garde son type.
        confidence: 0.25,
      ));
    }
    return trouves;
  }

  // --- Numéros du médico-social (P2-1268) -------------------------------------

  /// « Allocataire CAF : 1234567 K », « N° d'allocataire 1234567 ». La lettre
  /// de fin fait partie du numéro ; « A » devant un mot en minuscules est la
  /// préposition (« … A compter de mars »).
  static final RegExp _numeroAllocataire = RegExp(
    '(?<![A-Za-zÀ-ÿ])(?:(?:[Nn][°º]|[Nn]uméro|NUMÉRO|N[°º])$_h*'
    '(?:(?:d[\'’]|de$_h+l[\'’])$_h*)?)?'
    '(?:[Aa]llocataire|ALLOCATAIRE)(?:$_h+CAF)?(?![A-Za-zÀ-ÿ])'
    '$_liaisonDeProcedure'
    '([0-9]{5,9}(?:$_h?(?:A(?!$_h+[a-zà-ÿ])|[B-Z])(?![A-Za-zÀ-ÿ0-9]))?)'
    '(?![A-Za-z0-9]|[.,/:][0-9]|$_h?(?:%|€|EUR|euros?|h[0-9])|$_h[0-9]{3})',
  );

  /// « Réf. MDPH : 286047 », « N° MDPH », « Dossier MDPH n° », et « projet
  /// personnalisé n° 2026-156-D ». Le libellé dit un numéro : « MDPH » ou
  /// « projet » seuls n'annoncent rien.
  static final RegExp _numeroDeSuivi = RegExp(
    '(?<![A-Za-zÀ-ÿ])(?:'
    '(?:[Rr](?:[ée]f\\.?|[ée]férence)|RÉF\\.?|[Nn][°º]|[Nn]uméro|[Dd]ossier)'
    '$_h*(?:(?:de$_h+la|de|du|la)$_h+)?MDPH(?![A-Za-zÀ-ÿ])'
    '$_liaisonDeProcedure'
    '|(?:[Pp]rojet|PROJET)$_h+'
    '(?:(?:d[\'’]$_h*[Aa]ccompagnement$_h+)?[Pp]ersonnalisé|PERSONNALISÉ)'
    '$_h*(?:[Nn][°º]|N[°º]|[Nn]o\\.|[Nn]uméro|NUMÉRO)$_h*'
    '(?:[:=#\\u001F]$_h*)?'
    ')'
    '((?:[A-Z]{1,4}[\\-./]?)?[0-9]{2,}(?:[\\-./][A-Z0-9]{1,8}){0,4})'
    '(?![A-Za-z0-9]|$_h?(?:%|€|EUR|euros?|h[0-9])|$_h[0-9]{3})',
  );

  /// Trois chiffres au moins : « n° 3 » est un rang, « 2026 » une année.
  static List<DetectedEntity> _numerosDuMedicoSocial(String text) => [
        for (final motif in [_numeroAllocataire, _numeroDeSuivi])
          for (final match in motif.allMatches(text))
            if (_chiffres.allMatches(match.group(1)!).length >= 3 &&
                !_annee.hasMatch(match.group(1)!) &&
                !_formeDeDate.hasMatch(match.group(1)!))
              DetectedEntity(
                type: EntityType.identifiant,
                start: match.end - match.group(1)!.length,
                end: match.end,
                value: match.group(1)!,
                // Comme les pièces : un détecteur plus précis garde son type.
                confidence: 0.25,
              ),
      ];

  // --- Administration et protection sociale (P2-1297) -------------------------

  /// « numéro », « n° » et au besoin « de », « de ma » : sans ce mot, « fiscal »,
  /// « pension » ou « MSA » parlent d'argent ou d'un organisme.
  static const String _numeroDe = '(?:numéro|num\\.?|n[°º]|no\\.)$_h*'
      '(?:(?:de|d[\'’])$_h*(?:(?:mon|ma|son|sa|la|l[\'’])$_h*)?)?';

  /// Numéro fiscal, INE, étudiant, MSA et pension. « INE », « identifiant
  /// fiscal » et « identifiant national étudiant » désignent un numéro à eux
  /// seuls ; les autres mots veulent « numéro » ou « n° ». « Revenu fiscal de
  /// référence » n'a ni l'un ni l'autre : c'est un revenu. La valeur est le
  /// groupe 1, en chiffres groupés ou non, lettres de fin comprises.
  static final RegExp _numeroAdministratif = RegExp(
    '(?<![A-Za-zÀ-ÿ0-9])(?:'
    '$_numeroDe(?:fiscale?|INE|(?:national$_h+d[\'’])?étudiante?'
    '|MSA|pension)'
    '|(?:MSA|pension)$_h*(?:numéro|n[°º])'
    '|INE|identifiant$_h+(?:fiscal|national$_h+étudiant)'
    ')(?![A-Za-zÀ-ÿ])'
    '(?:$_h+de$_h+(?:référence|retraite))?'
    '(?:$_h+est(?:$_h+le)?(?![A-Za-zÀ-ÿ]))?'
    '["\']?$_h*(?:[:=#\\u001F]$_h*)?'
    '(?:(?:n[°º]|no\\.|numéro)$_h*:?$_h*)?'
    // Une date ou un montant derrière un blanc ne prolonge pas le numéro.
    '([0-9]{1,15}(?:(?:$_h(?!$_pasUnGroupe)|[.\\-])[0-9]{2,8}){0,6}'
    '(?:[A-Z]{1,2}(?![A-Za-zÀ-ÿ0-9]))?)'
    '(?![A-Za-z0-9]|[.,/:][0-9]|$_h?(?:%|€|EUR|euros?|h[0-9]))',
    caseSensitive: false,
  );

  /// Lettre de fin détachée (« 1234567 K »), en capitale seulement ; « A »
  /// devant un mot en minuscules est la préposition.
  static final RegExp _lettreDetachee = RegExp(
    '$_h(?:A(?!$_h+[a-zà-ÿ])|[B-Z])(?![A-Za-zÀ-ÿ0-9\'’])',
  );

  /// Cinq chiffres au moins (« pension n° 3 » est un rang), quinze au plus.
  static List<DetectedEntity> _numerosAdministratifs(String text) {
    final trouves = <DetectedEntity>[];
    for (final match in _numeroAdministratif.allMatches(text)) {
      final numero = match.group(1)!;
      final chiffres = _chiffres.allMatches(numero).length;
      if (chiffres < 5 ||
          chiffres > 15 ||
          _formeDeDate.hasMatch(numero) ||
          _desAnnees.hasMatch(numero)) {
        continue;
      }
      final debut = match.end - numero.length;
      final fin =
          _lettreDetachee.matchAsPrefix(text, match.end)?.end ?? match.end;
      trouves.add(DetectedEntity(
        type: EntityType.identifiant,
        start: debut,
        end: fin,
        value: text.substring(debut, fin),
        // Comme les pièces : un détecteur plus précis garde son type.
        confidence: 0.25,
      ));
    }
    return trouves;
  }

  // --- Badge (P2-1240) ---------------------------------------------------------

  /// Entre le libellé et la valeur : « n° », « : », une cellule.
  static const String _liaisonDeBadge = '$_h*(?:(?:[Nn][°º]|[Nn]uméro)$_h*)?'
      '(?:[:=|#\\u001F]$_h*)?';

  /// Ce qui fait du nombre une heure, une durée, un montant ou une quantité :
  /// « poste à 8 h », « Poste : 2 100 € », « 250 badges ».
  static const String _pasUneMesure = r'(?![A-Za-z0-9]|[.,/:\-][0-9]'
      '|$_h?(?:h(?![A-Za-zÀ-ÿ])|%|€|EUR|euros?|heures?)|$_h[0-9]{3})';

  static final RegExp _numeroDeBadge = RegExp(
    '(?<![A-Za-zÀ-ÿ])[Bb](?:adge|ADGE)(?![A-Za-zÀ-ÿ])$_liaisonDeBadge'
    '((?:[A-Z]{1,3}[ \\u00A0\\u202F\\-]?)?[0-9]{3,10})$_pasUneMesure',
  );

  static List<DetectedEntity> _badges(String text) => [
        for (final match in _numeroDeBadge.allMatches(text))
          DetectedEntity(
            type: EntityType.identifiant,
            start: match.end - match.group(1)!.length,
            end: match.end,
            value: match.group(1)!,
            // Comme les pièces : un détecteur plus précis garde son type.
            confidence: 0.25,
          ),
      ];

  // --- Numéros de soin (P2-1298) ---------------------------------------------

  static const String _numeroOuN = '(?:numéro|num\\.?|n[°º]|no\\.)';

  /// NDA, ordonnance, accident du travail et carte Vitale. « NDA » désigne un
  /// numéro à lui seul (suivi de cinq chiffres au moins) ; les autres veulent
  /// « numéro » ou « n° », devant ou derrière : « AT » ou « ordonnance » seuls
  /// ne sont pas un libellé. La valeur est le groupe 1.
  static final RegExp _numeroDeSoin = RegExp(
    '(?<![A-Za-zÀ-ÿ0-9])(?:'
    '$_numeroOuN$_h*(?:(?:de|d[\'’])$_h*(?:(?:la|l[\'’])$_h*)?)?'
    '(?:NDA|ordonnance|accident$_h+du$_h+travail|AT'
    '|(?:série$_h+de$_h+(?:la$_h+)?)?carte$_h+vitale'
    '|séjour$_h*\\($_h*NDA$_h*\\))'
    '|(?:ordonnance|accident$_h+du$_h+travail|AT|carte$_h+vitale)$_h*$_numeroOuN'
    '|NDA(?:$_h*$_numeroOuN)?'
    ')(?![A-Za-zÀ-ÿ])'
    '(?:$_h+est(?:$_h+le)?(?![A-Za-zÀ-ÿ]))?'
    '["\']?$_h*(?:[:=#\\u001F]$_h*)?'
    '(?:(?:n[°º]|no\\.|numéro)$_h*:?$_h*)?'
    // Une date ou un montant derrière un blanc ne prolonge pas le numéro.
    '((?:[A-Z]{1,4}[\\-./]?)?[0-9]{1,20}'
    '(?:(?:$_h(?!$_pasUnGroupe)|[.\\-/_])[0-9]{2,20}){0,6})'
    '(?![A-Za-z0-9]|[.,/:][0-9]|$_h?(?:%|€|EUR|euros?|h[0-9]))',
    caseSensitive: false,
  );

  /// Cinq chiffres au moins : « ordonnance n° 3 » est un rang.
  static List<DetectedEntity> _numerosDeSoin(String text) => [
        for (final match in _numeroDeSoin.allMatches(text))
          if (_chiffres.allMatches(match.group(1)!).length >= 5 &&
              !_formeDeDate.hasMatch(match.group(1)!) &&
              !_desAnnees.hasMatch(match.group(1)!))
            DetectedEntity(
              type: EntityType.identifiant,
              start: match.end - match.group(1)!.length,
              end: match.end,
              value: match.group(1)!,
              // Comme les pièces : un détecteur plus précis garde son type.
              confidence: 0.25,
            ),
      ];

  static bool _ressembleAUnIdentifiant(String valeur) {
    final chiffres = RegExp('[0-9]').allMatches(valeur).length;
    final lettres = RegExp('[A-Za-z]').allMatches(valeur).length;
    return chiffres >= 5 ||
        (chiffres >= 3 && lettres >= 1 && valeur.length >= 6);
  }

  /// P2-1542 : sigles des numéros professionnels et d'établissement, avec la
  /// longueur et le type de chacun.
  static const Map<String, (int, EntityType)> _numerosNommes = {
    'finess': (9, EntityType.finess),
    'adeli': (9, EntityType.adeli),
    'siren': (9, EntityType.siren),
    'siret': (14, EntityType.siren),
  };

  static final RegExp _sigle = RegExp(
    r'(?<![A-Za-zÀ-ÿ])(FINESS|ADELI|SIREN|SIRET)(?![A-Za-zÀ-ÿ])',
    caseSensitive: false,
  );

  /// Entre le sigle et son numéro : collé, deux points, « n° », ou le sigle
  /// seul à la ligne précédente, parenthèse ouvrante permise.
  static final RegExp _apresSigle = RegExp(
    '(?:$_h*:?$_h*\\r?\\n$_h*|$_h*:$_h*|$_h+(?:(?:n[°º]|numéro)$_h*:?$_h*)?'
    '|(?=[0-9(]))(?:\\($_h*)?',
  );

  /// Des chiffres séparés par des blancs, des points, des traits d'union ou des
  /// barres ; jamais une fin de ligne, rien qui les prolonge.
  static final RegExp _chiffresSepares = RegExp(
    '[0-9](?:(?:$_h*[.\\-\\u2011/]$_h*|$_h+)?[0-9])*'
    '(?![0-9A-Za-z])',
  );

  static final RegExp _ponctuationDeNumero = RegExp('[.\\-\\u2011/]');
  static final RegExp _nonChiffre = RegExp('[^0-9]');
  static final RegExp _separateurDeColonne = RegExp('[;|\\t]');

  /// Le numéro qui commence en [debut], s'il porte une ponctuation (les autres
  /// écritures sont l'affaire des détecteurs de `ecluse_core`), a la longueur
  /// de son [sigle] et une clé de Luhn juste.
  static DetectedEntity? _numeroNomme(String text, int debut, String sigle) {
    final m = _chiffresSepares.matchAsPrefix(text, debut);
    if (m == null || !_ponctuationDeNumero.hasMatch(m[0]!)) return null;
    final (longueur, type) = _numerosNommes[sigle]!;
    final chiffres = m[0]!.replaceAll(_nonChiffre, '');
    if (chiffres.length != longueur || !isLuhnValid(chiffres)) return null;
    return DetectedEntity(
      type: type,
      start: debut,
      end: m.end,
      value: m[0]!,
      confidence: 0.9,
    );
  }

  /// P2-1542 : « FINESS : 39.000.000.1 » ou « 390-000-001 » partait en clair
  /// (mesure P2-1521). Derrière son sigle, ou sous une colonne qui le porte
  /// (tableau à points-virgules, barres ou tabulations).
  static List<DetectedEntity> _numerosASeparateurs(String text) {
    final trouves = <DetectedEntity>[];
    for (final e in _sigle.allMatches(text)) {
      final sep = _apresSigle.matchAsPrefix(text, e.end);
      if (sep == null) continue;
      final n = _numeroNomme(text, sep.end, e[1]!.toLowerCase());
      if (n != null) trouves.add(n);
    }
    if (!_sigle.hasMatch(text) || !_separateurDeColonne.hasMatch(text)) {
      return trouves;
    }
    var colonnes = const <int, String>{};
    String? separateur;
    var debut = 0;
    for (final ligne in text.split('\n')) {
      final sep = separateur;
      if (sep == null || !ligne.contains(sep)) {
        separateur = _separateurDeColonne.firstMatch(ligne)?[0];
        colonnes = const {};
        if (separateur != null) {
          final titres = ligne.split(separateur);
          colonnes = {
            for (var i = 0; i < titres.length; i++)
              if (_enteteDeNumero.firstMatch(titres[i].trim()) case final t?)
                i: t[1]!.toLowerCase(),
          };
          if (colonnes.isEmpty) separateur = null;
        }
      } else {
        var position = debut;
        final cellules = ligne.split(sep);
        for (var i = 0; i < cellules.length; i++) {
          final sigle = colonnes[i];
          if (sigle != null) {
            // La cellule entière est le numéro, entre parenthèses au plus.
            var marge = cellules[i].length - cellules[i].trimLeft().length;
            var fin = position + cellules[i].trimRight().length;
            if (cellules[i].startsWith('(', marge)) {
              marge++;
              if (text.startsWith(')', fin - 1)) fin--;
            }
            final n = _numeroNomme(text, position + marge, sigle);
            if (n != null && n.end >= fin) trouves.add(n);
          }
          position += cellules[i].length + 1;
        }
      }
      debut += ligne.length + 1;
    }
    return trouves;
  }

  /// En-tête de colonne « FINESS », « N° SIRET », « Numéro ADELI ».
  static final RegExp _enteteDeNumero = RegExp(
    r'^(?:(?:n[°º]?|no|num\.?|numéro)[ \u00A0]*)?(finess|adeli|siren|siret)$',
    caseSensitive: false,
  );

  /// P2-1755 : derrière une étiquette déjà lue, une valeur groupée par trois
  /// n'était lue qu'à son premier groupe (« Matricule : [IDENTIFIANT] 241
  /// 535 ») ou pas du tout (« IPP : 806 337 608 »), et « Numéro de salarié »
  /// exigeait un deux-points. Le groupe 1 est la valeur entière.
  static final RegExp _groupeParTrois = RegExp(
    '(?<![A-Za-zÀ-ÿ0-9])(?:IPP|IEP|matricule|'
    '(?:numéro|num\\.?|n$_h?[°º]|no\\.?)'
    '$_h*(?:(?:de$_h+|d[\'’]$_h*))?(?:allocataire|(salarié(?:e)?)))'
    '(?![A-Za-zÀ-ÿ])$_h*'
    // P2-1771 : « IPP n° », « IPP - », et la valeur à la ligne suivante.
    '(?:(?:n[°º]|no\\.|num\\.|numéro)$_h*)?(?:[:=\\u001F–—-]$_h*)?'
    '(?:(?:\\r?\\n$_h*)?'
    '([0-9]{3}(?:(?:$_h{1,2}|\\t)[0-9]{3}){1,3}(?![0-9A-Za-z]|[.,/][0-9]))'
    '|([A-Za-z0-9][A-Za-z0-9/._-]{2,24}))',
    caseSensitive: false,
  );

  /// Ce qui suit un montant : « 100 000 euros » n'est pas un numéro (P2-1771).
  static final RegExp _uniteDeMontant = RegExp(
    '$_h*(?:€|(?:k€|euros?|EUR|UI)(?![A-Za-zÀ-ÿ]))',
    caseSensitive: false,
  );

  /// Un montant est rond — des groupes « 000 » seuls après le premier, écrits
  /// séparés — et suivi de son unité. « IPP : 806 337 000 € », « 482000 euros »
  /// et « 806 337 608 000 € » (colonne voisine) restent des numéros (sondes de
  /// #2467). Sous « matricule », rien n'est rendu.
  static bool _estUnMontantRond(String text, Match match, String valeur) =>
      !match.group(0)!.toLowerCase().startsWith('matricule') &&
      _rond.hasMatch(valeur) &&
      _uniteDeMontant.matchAsPrefix(text, match.end) != null;

  static final RegExp _rond = RegExp(r'^[0-9]{1,3}(?:\s+000)+$');

  /// « 2026-2027 » : deux années qui se suivent, pas un numéro.
  static bool _periodeDe(String valeur) {
    final m = RegExp(r'^(20[0-9]{2})[-/](20[0-9]{2})$').firstMatch(valeur);
    return m != null && int.parse(m.group(2)!) == int.parse(m.group(1)!) + 1;
  }

  static List<DetectedEntity> _groupesParTrois(String text) {
    final trouves = <DetectedEntity>[];
    for (final match in _groupeParTrois.allMatches(text)) {
      final groupee = match.group(2);
      final brute = groupee ?? match.group(3)!;
      final valeur = brute.replaceFirst(RegExp(r'[./_-]+$'), '');
      // D'un seul tenant, seul « salarié » n'était pas déjà lu sans « : ».
      if (groupee == null && match.group(1) == null) continue;
      if (!_ressembleAUnIdentifiant(valeur) ||
          _formeDeDate.hasMatch(valeur) ||
          _periodeDe(valeur) ||
          _estUnMontantRond(text, match, valeur)) {
        continue;
      }
      final debut = match.end - brute.length;
      trouves.add(DetectedEntity(
        type: EntityType.identifiant,
        start: debut,
        end: debut + valeur.length,
        value: valeur,
        confidence: 0.7,
      ));
    }
    return trouves;
  }

  @override
  List<DetectedEntity> detect(String text) {
    final trouves = <DetectedEntity>[..._groupesParTrois(text)];
    for (final match in _etiquette.allMatches(text)) {
      var valeur = match.group(1)!;
      // Ponctuation de fin de phrase : jamais dans l'identifiant.
      valeur = valeur.replaceFirst(RegExp(r'[./_-]+$'), '');
      if (!_ressembleAUnIdentifiant(valeur)) continue;
      final debut = match.start + match.group(0)!.lastIndexOf(match.group(1)!);
      trouves.add(DetectedEntity(
        type: _categorie(text.substring(match.start, debut)),
        start: debut,
        end: debut + valeur.length,
        value: valeur,
        confidence: 0.7,
      ));
    }
    for (final match in _dossierNu.allMatches(text)) {
      final valeur = match.group(1)!.replaceFirst(RegExp(r'[./_-]+$'), '');
      if (_formeDeDate.hasMatch(valeur)) continue;
      if (RegExp('[0-9]').allMatches(valeur).length < 6) continue;
      final debut = match.start + match.group(0)!.lastIndexOf(match.group(1)!);
      trouves.add(DetectedEntity(
        type: EntityType.identifiant,
        start: debut,
        end: debut + valeur.length,
        value: valeur,
        confidence: 0.7,
      ));
    }
    // Une valeur écartée peut être le libellé suivant (« ID patient : Matricule :
    // 88213 ») : la lecture reprend à son début, pas à sa fin (décision 284).
    var reprise = 0;
    while (reprise < text.length) {
      final lus = _compte.allMatches(text, reprise).iterator;
      if (!lus.moveNext()) break;
      final match = lus.current;
      reprise = match.end - match.group(3)!.length;
      final separateur = match.group(2);
      final valeur = match.group(3)!.replaceFirst(RegExp(r'[./_@\\-]+$'), '');
      if (valeur.length < 3 || _formeDeDate.hasMatch(valeur)) continue;
      final debut = match.end - match.group(3)!.length;
      if (_momentOuRang.hasMatch(valeur) &&
          _libelleDeSoin.hasMatch(text.substring(match.start, debut))) {
        continue;
      }
      if (!RegExp('[0-9]').hasMatch(valeur) &&
          (match.group(1) == null ||
              separateur == null ||
              _pasUnLogin.contains(valeur.toLowerCase()))) {
        continue;
      }
      reprise = match.end;
      trouves.add(DetectedEntity(
        type: EntityType.identifiant,
        start: debut,
        end: debut + valeur.length,
        value: valeur,
        // Sous les autres motifs : à étendue égale, ils l'emportent.
        confidence: 0.6,
      ));
    }
    for (final match in _ligneMatricule.allMatches(text)) {
      final valeur = match.group(1)!.replaceFirst(RegExp(r'[./_-]+$'), '');
      if (valeur.length < 3 ||
          _formeDeDate.hasMatch(valeur) ||
          !RegExp('[0-9]').hasMatch(valeur)) {
        continue;
      }
      final debut = match.start + match.group(0)!.lastIndexOf(match.group(1)!);
      trouves.add(DetectedEntity(
        type: EntityType.identifiant,
        start: debut,
        end: debut + valeur.length,
        value: valeur,
        confidence: 0.6,
      ));
    }
    for (final match in _compteBancaire.allMatches(text)) {
      final compte = _compteLu(text, match.group(1)!, match.end);
      if (compte == null) continue;
      final (debut, valeur) = compte;
      trouves.add(DetectedEntity(
        type: EntityType.identifiant,
        start: debut,
        end: debut + valeur.length,
        value: valeur,
        confidence: 0.6,
      ));
    }
    for (final match in _ibanTronque.allMatches(text)) {
      final valeur = match.group(1)!;
      if (_alnum.allMatches(valeur).length == 27) continue;
      trouves.add(DetectedEntity(
        // Pas `iban` : ce détecteur est écarté par le filtre des nombres
        // dictés, il ne produit aucun type validant.
        type: EntityType.identifiant,
        start: match.end - valeur.length,
        end: match.end,
        value: valeur,
        confidence: 0.6,
      ));
    }
    for (final match in _ip.allMatches(text)) {
      final valeur = match.group(1)!;
      if (valeur.split('.').any((o) => int.parse(o) > 255)) continue;
      final debut = match.start + match.group(0)!.lastIndexOf(valeur);
      trouves.add(DetectedEntity(
        type: EntityType.reseau,
        start: debut,
        end: debut + valeur.length,
        value: valeur,
        confidence: 0.7,
      ));
    }
    for (final match in _plaque.allMatches(text)) {
      // Numéro de lot, de série ou de référence au format d'une plaque (P2-77).
      final avant =
          text.substring(match.start > 30 ? match.start - 30 : 0, match.start);
      if (_contexteDeLot.hasMatch(avant)) continue;
      trouves.add(DetectedEntity(
        type: EntityType.vehicule,
        start: match.start,
        end: match.end,
        value: match.group(0)!,
        confidence: 0.7,
      ));
    }
    for (final match in _anciennePlaque.allMatches(text)) {
      final valeur = match.group(1)!;
      if (_uneMinuscule.hasMatch(valeur)) continue;
      trouves.add(DetectedEntity(
        type: EntityType.vehicule,
        start: match.end - valeur.length,
        end: match.end,
        value: valeur,
        confidence: 0.7,
      ));
    }
    for (final match in _plaqueEloignee.allMatches(text)) {
      final valeur = match.group(1)!;
      // Les paires de lettres d'une plaque SIV écrite sans trait d'union
      // peuvent aussi être des mots : « la plaque est de 120 cm ».
      final lettres = match.group(3);
      final suites = lettres != null
          ? [lettres]
          : valeur.contains('-')
              ? const <String>[]
              : [
                  valeur.substring(0, 2),
                  valeur.substring(valeur.length - 2),
                ];
      final immatriculation = _immatriculation.hasMatch(match.group(0)!);
      if (suites.any((suite) {
        final bas = suite.toLowerCase();
        return _uneMinuscule.hasMatch(suite) && _motsPasPlaque.contains(bas) ||
            !immatriculation && _unitesDePlaque.contains(bas);
      })) {
        continue;
      }
      if (!immatriculation && _plaqueSansVehicule.hasMatch(match.group(0)!)) {
        continue;
      }
      trouves.add(DetectedEntity(
        type: EntityType.vehicule,
        start: match.end - valeur.length,
        end: match.end,
        value: valeur,
        // Sous les lectures directes : à étendue égale, elles l'emportent.
        confidence: 0.6,
      ));
    }
    trouves.addAll(_pieces(text));
    trouves.addAll(_droits(text));
    trouves.addAll(_piecesNues(text));
    trouves.addAll(_reseauSansLibelle(text));
    trouves.addAll(_numerosDeSoignee(text));
    trouves.addAll(_numerosDeProcedure(text));
    trouves.addAll(_referencesDeJustice(text));
    trouves.addAll(_affairesEtDossiers(text));
    trouves.addAll(_numerosDeSoin(text));
    trouves.addAll(_numerosDeContrat(text));
    trouves.addAll(_badges(text));
    trouves.addAll(_numerosDuMedicoSocial(text));
    trouves.addAll(_numerosAdministratifs(text));
    _separes(_libelleSepare, text, trouves);
    _separes(_libelleSepareAPrefixe, text, trouves);
    _separes(_libelleSepareDroit, text, trouves);
    for (final match in _compteAPrefixe.allMatches(text)) {
      final valeur = match.group(1)!.replaceFirst(RegExp(r'[./_\\-]+$'), '');
      if (!_ressembleAUnIdentifiant(valeur)) continue;
      final debut = match.end - match.group(1)!.length;
      trouves.add(DetectedEntity(
        type: EntityType.identifiant,
        start: debut,
        end: debut + valeur.length,
        value: valeur,
        confidence: 0.25,
      ));
    }
    _separes(_libelleSepareDeDossier, text, trouves, horsQuantites: true);
    _separes(_libelleSepareDeDossierAPrefixe, text, trouves,
        horsQuantites: true);
    _separes(_libelleSepareDeCompteAPrefixe, text, trouves,
        horsQuantites: true);
    _separes(_libelleAParenthese, text, trouves, horsQuantites: true);
    // Une plaque ou une adresse IP étiquetée est trouvée par les deux motifs :
    // on garde un seul intervalle par position.
    trouves
        .sort((a, b) => a.start != b.start ? a.start - b.start : b.end - a.end);
    final sortie = <DetectedEntity>[];
    for (final e in trouves) {
      if (sortie.isNotEmpty && e.start < sortie.last.end) {
        // Chevauchement partiel (« login : x@2001:db8::1 ») : ce qui dépasse
        // reste masqué.
        final fin = sortie.last.end;
        if (e.end > fin) {
          sortie.add(DetectedEntity(
            type: e.type,
            start: fin,
            end: e.end,
            value: text.substring(fin, e.end),
            confidence: e.confidence,
          ));
        }
        continue;
      }
      sortie.add(e);
    }
    return [..._jointes(text, sortie), ..._numerosASeparateurs(text)];
  }
}
