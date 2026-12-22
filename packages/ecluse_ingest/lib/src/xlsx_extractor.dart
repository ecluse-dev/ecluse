import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import 'docx_xml.dart' show maxSafeXmlTags;
import 'ingest_result.dart';
import 'magic_bytes.dart';
import 'motif_refus.dart';
import 'pdf/pdf_guard.dart' show pdfRefusalEncrypted;
import 'refus_archive.dart';
import 'xlsx_xml.dart';
import 'xml_guards.dart';
import 'zip_guard.dart';

const String _espaceTableur =
    'http://schemas.openxmlformats.org/spreadsheetml/2006/main';
const String _espaceRelations =
    'http://schemas.openxmlformats.org/package/2006/relationships';
const String _typeRelation =
    'http://schemas.openxmlformats.org/officeDocument/2006/relationships/';

/// Extrait le texte d'un classeur `.xlsx` tel que l'utilisateur le voit
/// (P2-810, spec `agent/specs/P2-809.md`).
///
/// Ce qui n'est pas lu est signalé par un avertissement ou fait refuser le
/// fichier. [maxOctets], [maxBalises] et [maxCaracteres] valent pour **toutes
/// les parties lues ensemble** : un plafond par partie ne borne rien quand leur
/// nombre est libre (P2-741). Ce sont des paramètres de test.
IngestResult ingestXlsx(List<int> bytes,
    {int maxOctets = maxSafeZipEntryBytes,
    int maxBalises = maxSafeXmlTags,
    int maxCaracteres = maxSafeExtractedChars}) {
  if (!bytesStartWith(bytes, zipLocalFileSignature)) {
    // Un classeur protégé par mot de passe n'est pas un ZIP : le format le
    // range dans un conteneur OLE, sous le nom « EncryptedPackage ».
    if (bytesStartWith(bytes, _signatureOle) && _contient(bytes, _nomChiffre)) {
      return const IngestRefused(
        'Fichier .xlsx refusé : classeur protégé par mot de passe. '
        'Enregistrez-en une copie sans mot de passe, puis recommencez.',
        code: pdfRefusalEncrypted,
      );
    }
    return const IngestRefused(
      'Le fichier .xlsx est illisible : signature ZIP absente en tête de '
      'fichier (extension et contenu incohérents), fichier refusé.',
    );
  }

  // `Archive` ne garde que la dernière de deux entrées du même nom (P2-743).
  final noms = <String>{};
  var enDouble = false;
  final Archive archive;
  try {
    archive = ZipDecoder().decodeBytes(bytes, callback: (entree) {
      if (!noms.add(entree.name.toLowerCase())) enDouble = true;
    });
  } catch (error) {
    return refusArchive('.xlsx', error);
  }
  if (archive.isEmpty) {
    return const IngestRefused(
      'Archive .xlsx corrompue ou illisible : aucune entrée lisible.',
    );
  }
  if (enDouble) {
    return const IngestRefused(
      'Fichier .xlsx refusé : une même partie figure plusieurs fois dans '
      "l'archive (contenu ambigu).",
    );
  }

  final parties = _Parties(archive, maxOctets, maxBalises);
  try {
    return _lis(parties, maxCaracteres);
  } on RefusTableur catch (e) {
    return e.refus;
  } on ZipBombDetected {
    return const IngestRefused(
      'Fichier .xlsx refusé : le classeur dépasse la taille maximale autorisée '
      'une fois décompressé (protection zip bomb).',
      code: refusArchiveTropDense,
    );
  } on ExtractedTextTooLong {
    return const IngestRefused(
      'Fichier .xlsx refusé : le texte extrait dépasse la longueur maximale '
      'autorisée (document trop dense).',
      code: refusArchiveTropDense,
    );
  } catch (_) {
    // L'erreur n'est pas reprise : elle pourrait citer une valeur.
    return const IngestRefused(
      'Fichier .xlsx refusé : contenu XML du classeur malformé ou incohérent.',
      code: refusXmlMalforme,
    );
  }
}

IngestResult _lis(_Parties parties, int maxCaracteres) {
  final depart = parties.relations('_rels/.rels').values.where(
        (r) => r.type == '${_typeRelation}officeDocument',
      );
  // Le point d'entrée est vérifié : un second classeur dans l'archive, seul
  // ouvert par le tableur, ferait lire autre chose que ce que l'on voit.
  if (depart.length != 1 || _cible(depart.single, '') != _classeur) {
    _introuvable();
  }
  final classeur =
      Classeur.lis(parties.xml(_classeur, 'workbook', _espaceTableur));
  final relations = parties.relations('xl/_rels/workbook.xml.rels');

  String? partieUnique(String type) {
    final r = [
      for (final r in relations.values)
        if (r.type == '$_typeRelation$type') r,
    ];
    if (r.length > 1) _introuvable();
    return r.isEmpty ? null : _cible(r.single, 'xl');
  }

  final chaines = partieUnique('sharedStrings');
  final styles = partieUnique('styles');
  final contexte = ContexteTableur(
    chaines: chaines == null
        ? const []
        : lisChaines(parties.xml(chaines, 'sst', _espaceTableur)),
    formats: styles == null
        ? const []
        : lisFormats(parties.xml(styles, 'styleSheet', _espaceTableur)),
    date1904: classeur.date1904,
  );
  if (classeur.autreContenu) {
    contexte.avertissements.add(avertPartiesIgnorees);
  }

  final sortie = TexteBorne(maxCaracteres);
  var aucuneValeur = true;
  for (final declaree in classeur.feuilles) {
    final relation = relations[declaree.relation];
    if (relation == null) _introuvable();
    Feuille? feuille;
    // Feuille de graphique ou de macros : numérotée, sa partie signalée.
    if (relation.type == '${_typeRelation}worksheet') {
      feuille = Feuille.lis(
          parties.xml(_cible(relation, 'xl'), 'worksheet', _espaceTableur),
          contexte,
          masquee: declaree.masquee);
    }
    if (declaree.masquee) continue;
    contexte.ecrisEnTeteFeuille(sortie);
    if (feuille != null && !feuille.vide) {
      aucuneValeur = false;
      feuille.ecris(sortie);
    }
  }
  if (parties.resteNonLu) contexte.avertissements.add(avertPartiesIgnorees);

  return IngestedText(
    // Sans valeur lue, il ne reste que les en-têtes « Feuille n » : la page
    // annonce « rien ne sera envoyé », le texte doit le tenir (P2-865).
    text: aucuneValeur ? '' : sortie.texte,
    format: IngestFormat.xlsx,
    warnings: [
      if (aucuneValeur) 'empty',
      ...contexte.avertissements,
      if (contexte.masquees > 0) '$avertContenuMasque:${contexte.masquees}',
      // Sans texte, aucun onglet n'est renommé « Feuille n » : rien à dire.
      if (contexte.avertissementNoms case final a? when !aucuneValeur) a,
    ],
  );
}

const String _classeur = 'xl/workbook.xml';

Never _introuvable() => throw const RefusTableur(IngestRefused(
      'Fichier .xlsx invalide : une partie du classeur est absente de '
      "l'archive, ambiguë ou située hors du fichier.",
    ));

/// Nom, dans l'archive, de la partie citée par [relation] depuis [dossier].
String _cible(Relation relation, String dossier) {
  if (relation.externe) _introuvable();
  final cible = relation.cible;
  final morceaux = <String>[
    if (!cible.startsWith('/') && dossier.isNotEmpty) dossier,
  ];
  for (final m in cible.split('/')) {
    if (m == '..') {
      if (morceaux.isEmpty) _introuvable();
      morceaux.removeLast();
    } else if (m.isNotEmpty && m != '.') {
      morceaux.add(m);
    }
  }
  return morceaux.join('/');
}

/// Parties de l'archive : lues sous un budget commun, et relevées, pour que
/// toute partie **non lue** soit signalée.
final class _Parties {
  _Parties(this._archive, this._octets, this._balises);

  final Archive _archive;
  int _octets;
  int _balises;
  final Set<String> _lues = {};

  ElementXml xml(String nom, String racine, String espace) {
    final fichier = _archive.findFile(nom);
    // Une partie lue deux fois (deux feuilles, une seule partie) ferait
    // grossir le texte sans que le fichier grossisse.
    if (fichier == null || !_lues.add(nom)) _introuvable();
    if (fichier.size > _octets) throw const ZipBombDetected();
    final Uint8List contenu;
    try {
      contenu = decompressBounded(fichier, _octets);
    } on ZipBombDetected {
      rethrow;
    } catch (error) {
      throw RefusTableur(
          refusArchive('.xlsx', error, etape: 'partie du classeur'));
    }
    _octets -= contenu.length;
    for (final octet in contenu) {
      if (octet == 0x3C && --_balises < 0) {
        throw const RefusTableur(IngestRefused(
          'Fichier .xlsx refusé : le classeur contient trop de balises '
          '(document trop dense).',
          code: refusArchiveTropDense,
        ));
      }
    }
    final texte = utf8.decode(contenu);
    final refus = namespacePrefixRefusal(texte,
            namespace: espace, expectedPrefix: null, format: '.xlsx') ??
        unsupportedXmlRefusal(texte, format: '.xlsx');
    if (refus != null) {
      throw RefusTableur(IngestRefused(refus, code: refusXmlMalforme));
    }
    return lisXml(texte, racine: racine, espace: espace);
  }

  Map<String, Relation> relations(String nom) =>
      lisRelations(xml(nom, 'Relationships', _espaceRelations));

  /// Parties sans texte de l'utilisateur : réglages, thème, relations et
  /// propriétés du fichier (comme pour `.docx`). Liste fermée : une partie
  /// oubliée ici est signalée, jamais tue.
  static final RegExp _neutre = RegExp(r'^(?:\[Content_Types\]\.xml'
      r'|(?:.*/)?_rels/[^/]*\.rels'
      r'|docProps/(?:app|core)\.xml'
      r'|xl/theme/[^/]+\.xml'
      r'|xl/calcChain\.xml'
      r'|xl/printerSettings/[^/]+\.bin)$');

  bool get resteNonLu => _archive.files.any((f) {
        if (f.name.endsWith('/') ||
            _lues.contains(f.name) ||
            _neutre.hasMatch(f.name)) {
          return false;
        }
        if (f.name == 'docProps/custom.xml') {
          return !_estCustomXmlSansPropriete(f);
        }
        return true;
      });

  /// `true` seulement si `docProps/custom.xml` est lisible, dans les limites
  /// de lecture en place, et ne contient aucune balise `property`. Dans tous
  /// les autres cas (propriété présente, fichier illisible, XML invalide,
  /// trop gros), on renvoie `false` pour garder l'avertissement `ignored_parts`.
  bool _estCustomXmlSansPropriete(ArchiveFile fichier) {
    if (fichier.size > _octets) return false;
    final Uint8List contenu;
    try {
      contenu = decompressBounded(fichier, _octets);
    } catch (_) {
      return false;
    }
    final String texte;
    try {
      texte = utf8.decode(contenu);
    } catch (_) {
      return false;
    }
    final ElementXml document;
    try {
      document = lisXml(
        texte,
        racine: 'Properties',
        espace:
            'http://schemas.openxmlformats.org/officeDocument/2006/custom-properties',
      );
    } catch (_) {
      return false;
    }
    return !_contientBalise(document, 'property');
  }

  bool _contientBalise(ElementXml element, String nom) {
    if (element.nom == nom) return true;
    for (final enfant in element.enfants) {
      if (_contientBalise(enfant, nom)) return true;
    }
    return false;
  }
}

/// Conteneur OLE : `.xls`, ou classeur protégé par mot de passe.
const List<int> _signatureOle = [
  0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1, 0x1A, 0xE1, //
];

/// « EncryptedPackage » en UTF-16, tel que l'annuaire OLE l'écrit.
final List<int> _nomChiffre = [
  for (final c in 'EncryptedPackage'.codeUnits) ...[c, 0],
];

bool _contient(List<int> octets, List<int> motif) {
  for (var i = 0; i + motif.length <= octets.length; i++) {
    var j = 0;
    while (j < motif.length && octets[i + j] == motif[j]) {
      j++;
    }
    if (j == motif.length) return true;
  }
  return false;
}
