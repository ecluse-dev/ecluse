import 'package:archive/archive.dart';

import 'docx_xml.dart' show maxSafeXmlTags;
import 'ingest_result.dart';
import 'magic_bytes.dart';
import 'motif_refus.dart';
import 'parties_archive.dart';
import 'pdf/pdf_guard.dart' show pdfRefusalEncrypted, pdfRefusalNoText;
import 'pptx_xml.dart';
import 'refus_archive.dart';
import 'xlsx_xml.dart'
    show
        ElementXml,
        Relation,
        RefusTableur,
        TexteBorne,
        avertContenuMasque,
        avertPartiesIgnorees;
import 'zip_guard.dart';

const String _typeRelation =
    'http://schemas.openxmlformats.org/officeDocument/2006/relationships/';
const String _presentation = 'ppt/presentation.xml';

/// Extrait le texte d'une présentation `.pptx` (P2-1243, spec
/// `agent/specs/P2-982.md`) : diapositives dans l'ordre annoncé par la
/// présentation, puis les notes de chacune.
///
/// Dans une diapositive, l'ordre est celui du fichier (ordre d'empilement) :
/// trier par position serait une supposition. Ce qui n'est pas lu est signalé
/// ou fait refuser le fichier. [maxOctets], [maxBalises] et [maxCaracteres],
/// paramètres de test, valent pour **toutes les parties lues ensemble**.
IngestResult ingestPptx(List<int> bytes,
    {int maxOctets = maxSafeZipEntryBytes,
    int maxBalises = maxSafeXmlTags,
    int maxCaracteres = maxSafeExtractedChars}) {
  if (!bytesStartWith(bytes, zipLocalFileSignature)) {
    // Une présentation protégée par mot de passe est un conteneur OLE.
    if (bytesStartWith(bytes, _signatureOle) && _contient(bytes, _nomChiffre)) {
      return const IngestRefused(
        'Fichier .pptx refusé : présentation protégée par mot de passe. '
        'Enregistrez-en une copie sans mot de passe, puis recommencez.',
        code: pdfRefusalEncrypted,
      );
    }
    return const IngestRefused(
      'Le fichier .pptx est illisible : signature ZIP absente en tête de '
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
    return refusArchive('.pptx', error);
  }
  if (archive.isEmpty) {
    return const IngestRefused(
      'Archive .pptx corrompue ou illisible : aucune entrée lisible.',
    );
  }
  if (enDouble) {
    return const IngestRefused(
      'Fichier .pptx refusé : une même partie figure plusieurs fois dans '
      "l'archive (contenu ambigu).",
    );
  }

  try {
    return _Lecture(
            archive,
            PartiesArchive(archive,
                octets: maxOctets,
                balises: maxBalises,
                format: '.pptx',
                contenant: 'la présentation',
                etape: 'partie de la présentation',
                neutre: _neutre,
                absente: _introuvable),
            TexteBorne(maxCaracteres))
        .lis();
  } on RefusTableur catch (e) {
    return e.refus;
  } on ZipBombDetected {
    return const IngestRefused(
      'Fichier .pptx refusé : la présentation dépasse la taille maximale '
      'autorisée une fois décompressée (protection zip bomb).',
      code: refusArchiveTropDense,
    );
  } on ExtractedTextTooLong {
    return const IngestRefused(
      'Fichier .pptx refusé : le texte extrait dépasse la longueur maximale '
      'autorisée (document trop dense).',
      code: refusArchiveTropDense,
    );
  } catch (_) {
    // L'erreur n'est pas reprise : elle pourrait citer une valeur.
    return const IngestRefused(
      'Fichier .pptx refusé : contenu XML de la présentation malformé ou '
      'incohérent.',
      code: refusXmlMalforme,
    );
  }
}

final class _Lecture {
  _Lecture(this._archive, this._parties, this._sortie);

  final Archive _archive;
  final PartiesArchive _parties;
  final TexteBorne _sortie;
  final ContexteDiapositives _contexte = ContexteDiapositives();

  ElementXml _xml(String nom, String racine) =>
      _parties.xml(nom, racine, espacePresentation,
          prefixe: 'p', autresPrefixes: espacesAssocies);

  IngestResult lis() {
    final depart = _parties.relations('_rels/.rels').values.where(
          (r) => r.type == '${_typeRelation}officeDocument',
        );
    // Une seconde présentation, seule ouverte par le logiciel, ferait lire
    // autre chose que ce que l'on voit.
    if (depart.length != 1 || _cible(depart.single, '') != _presentation) {
      _introuvable();
    }
    final racine = _xml(_presentation, 'p:presentation');
    final annoncees = racine.enfant('p:sldIdLst')?.enfants ?? const [];
    final relations = annoncees.isEmpty
        ? const <String, Relation>{}
        : _parties.relations('ppt/_rels/presentation.xml.rels');

    var masquees = 0;
    for (final declaree in annoncees) {
      final relation = relations[declaree.attributs['r:id']];
      if (declaree.nom != 'p:sldId' ||
          relation == null ||
          relation.type != '${_typeRelation}slide') {
        _introuvable();
      }
      final partie = _cible(relation, 'ppt');
      final diapositive = _xml(partie, 'p:sld');
      final masquee =
          const {'0', 'false', 'off'}.contains(diapositive.attributs['show']);
      final notes = _notes(partie);
      if (masquee) {
        masquees++;
        continue;
      }
      final lignes = _contexte.lignes(diapositive);
      if (notes != null) lignes.addAll(_contexte.lignes(notes, notes: true));
      if (lignes.isEmpty) continue;
      if (_sortie.longueur > 0) _sortie.ecris('\n');
      for (final ligne in lignes) {
        _sortie
          ..ecris(ligne)
          ..ecris('\n');
      }
    }

    // Masques et dispositions : jamais lus, signalés s'ils portent un texte à
    // eux (hors des zones réservées, dont le texte est celui du modèle).
    for (final f in _archive.files) {
      final m = _modele.firstMatch(f.name);
      if (m == null) continue;
      if (_contexte.aUnTextePropre(_xml(f.name, 'p:${_racines[m[1]]}'))) {
        _contexte.avertissements.add(avertPartiesIgnorees);
      }
    }
    if (_parties.resteNonLu) {
      _contexte.avertissements.add(avertPartiesIgnorees);
    }

    var image = _contexte.image;
    var objet = _contexte.objet;
    for (final f in _archive.files) {
      if (f.name.endsWith('/')) continue;
      if (_imageRangee.hasMatch(f.name)) image = true;
      if (_objetRange.hasMatch(f.name)) objet = true;
    }

    final texte = _sortie.texte;
    if (texte.isEmpty && (image || objet)) {
      return const IngestRefused(
        'Fichier .pptx refusé : aucun texte lisible, la présentation ne porte '
        'que des images, des graphiques ou des objets, qui ne sont pas lus.',
        // Code de la spec, partagé avec le PDF : le journal le traduit en
        // `pdf_image`, faute de motif propre aux présentations.
        code: pdfRefusalNoText,
      );
    }
    masquees += _contexte.masques;
    return IngestedText(
      text: texte,
      format: IngestFormat.pptx,
      warnings: [
        if (texte.isEmpty) 'empty',
        ..._contexte.avertissements,
        if (image) 'images_non_traitees',
        if (masquees > 0) '$avertContenuMasque:$masquees',
      ],
    );
  }

  /// Page de notes de la diapositive [partie], `null` si elle n'en a pas. Lue
  /// même pour une diapositive masquée, pour ne pas la signaler deux fois.
  ElementXml? _notes(String partie) {
    final barre = partie.lastIndexOf('/');
    final dossier = partie.substring(0, barre);
    final rels = '$dossier/_rels/${partie.substring(barre + 1)}.rels';
    if (_archive.findFile(rels) == null) return null;
    final notes = [
      for (final r in _parties.relations(rels).values)
        if (r.type == '${_typeRelation}notesSlide') r,
    ];
    if (notes.isEmpty) return null;
    if (notes.length > 1) _introuvable();
    return _xml(_cible(notes.single, dossier), 'p:notes');
  }
}

Never _introuvable() => throw const RefusTableur(IngestRefused(
      'Fichier .pptx invalide : une partie de la présentation est absente de '
      "l'archive, ambiguë ou située hors du fichier.",
      code: refusXmlMalforme,
    ));

/// Nom, dans l'archive, de la partie citée par [relation] depuis [dossier]. Une
/// relation externe n'est jamais suivie.
String _cible(Relation relation, String dossier) {
  if (relation.externe) _introuvable();
  final cible = relation.cible;
  final morceaux = <String>[
    if (!cible.startsWith('/') && dossier.isNotEmpty) ...dossier.split('/'),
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

final RegExp _modele = RegExp(
    r'^ppt/(slideMaster|slideLayout|notesMaster|handoutMaster)s/[^/]+\.xml$');

const Map<String, String> _racines = {
  'slideMaster': 'sldMaster',
  'slideLayout': 'sldLayout',
  'notesMaster': 'notesMaster',
  'handoutMaster': 'handoutMaster',
};

final RegExp _imageRangee = RegExp(
    r'^ppt/media/[^/]+\.(?:png|jpe?g|gif|bmp|tiff?|webp|svg|emf|wmf)$',
    caseSensitive: false);

final RegExp _objetRange = RegExp(r'^ppt/(?:charts|diagrams|embeddings)/');

/// Parties sans texte de l'utilisateur : réglages, thème, styles de tableau,
/// relations, propriétés et vignette. Les images ont leur propre avertissement.
/// Liste fermée : une partie oubliée ici est signalée, jamais tue.
final RegExp _neutre = RegExp(
    r'^(?:\[Content_Types\]\.xml'
    r'|(?:.*/)?_rels/[^/]*\.rels'
    r'|docProps/(?:app|core)\.xml'
    r'|docProps/thumbnail\.jpe?g'
    r'|ppt/(?:presProps|viewProps|tableStyles)\.xml'
    r'|ppt/theme/[^/]+\.xml'
    r'|ppt/printerSettings/[^/]+\.bin'
    r'|ppt/media/[^/]+\.(?:png|jpe?g|gif|bmp|tiff?|webp|svg|emf|wmf))$',
    caseSensitive: false);

/// Conteneur OLE : `.ppt`, ou présentation protégée par mot de passe.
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
