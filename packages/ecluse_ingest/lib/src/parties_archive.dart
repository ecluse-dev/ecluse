import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import 'ingest_result.dart';
import 'motif_refus.dart';
import 'refus_archive.dart';
import 'xlsx_xml.dart';
import 'xml_guards.dart';
import 'zip_guard.dart';

const String _espaceRelations =
    'http://schemas.openxmlformats.org/package/2006/relationships';

/// Parties d'une archive bureautique : lues sous un budget commun, et relevées,
/// pour que toute partie **non lue** soit signalée (P2-1185, repris du lecteur
/// `.xlsx`, P2-810).
///
/// Un classeur ou une présentation a des dizaines de parties, en nombre libre :
/// un plafond par partie ne borne rien (P2-741). [octets] et [balises] sont ce
/// qu'il reste pour **toutes les parties ensemble**.
///
/// Les refus sortent en [RefusTableur] (motif prêt à rendre) ou en
/// [ZipBombDetected] : à l'appelant de les traduire. Aucun ne cite le contenu.
final class PartiesArchive {
  PartiesArchive(
    this._archive, {
    required int octets,
    required int balises,
    required this.format,
    required this.contenant,
    required this.etape,
    required RegExp neutre,
    required Never Function() absente,
  })  : _octets = octets,
        _balises = balises,
        _neutre = neutre,
        _absente = absente;

  final Archive _archive;
  int _octets;
  int _balises;
  final Set<String> _lues = {};

  /// Extension citée dans les motifs (« .xlsx »).
  final String format;

  /// Ce que le motif nomme (« le classeur »).
  final String contenant;

  /// Étape citée quand une partie ne se décompresse pas (« partie du
  /// classeur »).
  final String etape;

  /// Parties sans texte de l'utilisateur, jamais signalées.
  final RegExp _neutre;

  /// Refus du lecteur pour une partie absente ou lue deux fois.
  final Never Function() _absente;

  /// [prefixe] et [autresPrefixes] : voir [lisXml].
  ElementXml xml(String nom, String racine, String espace,
      {String? prefixe, Map<String, String> autresPrefixes = const {}}) {
    final fichier = _archive.findFile(nom);
    // Une partie lue deux fois (deux feuilles, une seule partie) ferait
    // grossir le texte sans que le fichier grossisse.
    if (fichier == null || !_lues.add(nom)) _absente();
    if (fichier.size > _octets) throw const ZipBombDetected();
    final Uint8List contenu;
    try {
      contenu = decompressBounded(fichier, _octets);
    } on ZipBombDetected {
      rethrow;
    } catch (error) {
      throw RefusTableur(refusArchive(format, error, etape: etape));
    }
    _octets -= contenu.length;
    for (final octet in contenu) {
      if (octet == 0x3C && --_balises < 0) {
        throw RefusTableur(IngestRefused(
          'Fichier $format refusé : $contenant contient trop de balises '
          '(document trop dense).',
          code: refusArchiveTropDense,
        ));
      }
    }
    final texte = utf8.decode(contenu);
    var refus = namespacePrefixRefusal(texte,
            namespace: espace, expectedPrefix: prefixe, format: format) ??
        unsupportedXmlRefusal(texte, format: format);
    for (final MapEntry(:key, :value) in autresPrefixes.entries) {
      refus ??= namespacePrefixRefusal(texte,
          namespace: value, expectedPrefix: key, format: format);
    }
    if (refus != null) {
      throw RefusTableur(IngestRefused(refus, code: refusXmlMalforme));
    }
    return lisXml(texte,
        racine: racine,
        espace: espace,
        prefixe: prefixe,
        autresPrefixes: autresPrefixes);
  }

  Map<String, Relation> relations(String nom) =>
      lisRelations(xml(nom, 'Relationships', _espaceRelations));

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

  /// `true` seulement si `docProps/custom.xml` est la racine vide qu'écrit
  /// LibreOffice (P2-876). Forme exacte exigée : tout autre contenu (propriété,
  /// texte, commentaire, DTD, fichier illisible ou trop gros) reste signalé.
  static bool _estCustomXmlSansPropriete(ArchiveFile fichier) {
    if (fichier.size > _octetsProprietesVides) return false;
    try {
      return _proprietesVides.hasMatch(
          utf8.decode(decompressBounded(fichier, _octetsProprietesVides)));
    } catch (_) {
      return false;
    }
  }

  static const int _octetsProprietesVides = 4096;

  static final RegExp _proprietesVides = RegExp(r'^\s*(?:<\?xml [^<>]*\?>\s*)?'
      r'<Properties(?:\s+xmlns(?::\w+)?="[^"<>]*")*\s*'
      r'(?:/>|>\s*</Properties\s*>)\s*$');
}
