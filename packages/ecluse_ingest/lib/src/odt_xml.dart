/// Micro-extracteur de texte pour `content.xml` (format OpenDocument des
/// fichiers `.odt`).
///
/// Volontairement étroit plutôt que générique, comme `docx_xml.dart` :
/// contrairement à l'OOXML, où le texte est toujours dans une balise
/// feuille (`<w:t>`), l'OpenDocument place le texte directement entre les
/// balises de bloc
/// (`<text:p>du texte <text:span>stylé</text:span> encore du texte</text:p>`),
/// sans balise de run intermédiaire. L'extraction
/// utilise donc un compteur de profondeur plutôt qu'une bascule sur une
/// seule balise : tout texte rencontré alors qu'on est descendu dans un
/// `<text:p>`, `<text:h>` ou `<text:list-item>` est capturé, quelles que
/// soient les balises de mise en forme (`text:span`, `text:a`, …)
/// traversées entre-temps.
///
/// Balises traitées :
/// - `<text:p>`, `<text:h>`, `<text:list-item>` : zone de capture de texte
///   (profondeur += 1 à l'ouverture, -= 1 à la fermeture).
/// - `</text:p>` / `</text:h>` : fin de paragraphe/titre -> `\n`.
///   `</text:list-item>` ne réémet pas de `\n` : le `<text:p>` qu'il
///   contient l'a déjà fait, l'émettre aussi doublerait la ligne vide.
/// - `<text:tab/>` : tabulation -> `\t`.
/// - `<text:line-break/>` : saut de ligne -> `\n`.
/// - `<text:s/>` (espace codée, P2-1331) : **une** espace, et seulement s'il n'y
///   a pas déjà un blanc avant. Sans elle, « SignatureMme X » part en clair.
///   `text:c` n'est pas suivi : LibreOffice écrit une espace ordinaire avant
///   `text:s`, et des espaces doublées coupent un téléphone, qui part en clair.
///
/// - Paragraphe ou tableau ouvert à l'intérieur d'un paragraphe (zone de
///   texte, forme, note) : séparé de ce qui précède (P2-1315), sinon un nom
///   collé au mot d'avant (« SignatureMme X ») part en clair.
///
/// - Image ou forme (`draw:frame`, `draw:g`, …) entre deux mots sans espace
///   (P2-1339) : voir [separeImage].
///
/// - Tableaux (P2-65) : `</table:table-cell>` -> tabulation entre cellules,
///   `</table:table-row>` -> `\n` ; dans une cellule, paragraphes, tabulations et
///   sauts de ligne deviennent des espaces ; une cellule couverte
///   (`table:covered-table-cell`) ou répétée (`table:number-columns-repeated`) garde
///   le même nombre de champs ; un tableau imbriqué reste dans la cellule parente,
///   sauf la liste d'un encadré de mise en page : voir [TableauxImbriques].
///
/// - `<text:tracked-changes>` et `<office:annotation>` (P2-875) : rien n'y est
///   lu. Le texte supprimé en suivi des modifications et les commentaires ne
///   sont pas à l'écran : l'utilisateur ne peut pas les relire avant l'envoi.
///   Le texte inséré et non accepté est dans le corps, donc lu.
///
/// - `<office:binary-data>` (P2-897) : une image ou un objet incorporé en
///   base64. Ce n'est pas du texte : rien n'y est lu, et l'appelant le signale.
///
/// Tout le reste (styles `<style:*>`, métadonnées `<office:meta>`,
/// balises de mise en forme inline) est ignoré : hors d'une zone de
/// capture, aucun texte n'est copié.
library;

import 'docx_xml.dart'
    show TableauxImbriques, balisesXml, separeImage, verifieLongueur;
import 'zip_guard.dart';

final RegExp _entityPattern =
    RegExp('&(#x[0-9A-Fa-f]+|#[0-9]+|amp|lt|gt|quot|apos);');

const _captureTags = {'text:p', 'text:h', 'text:list-item'};
const _paragraphEndTags = {'text:p', 'text:h'};
const _donneesBinaires = 'office:binary-data';
const _images = {
  'draw:frame',
  'draw:g',
  'draw:custom-shape',
  'draw:rect',
  'draw:ellipse',
  'draw:line',
  'draw:connector',
  'draw:polygon',
  'draw:polyline',
  'draw:path',
  'draw:measure',
  'draw:caption',
  'draw:control',
};
const _blocsNonLus = {
  'text:tracked-changes',
  'office:annotation',
  _donneesBinaires,
};

/// Lève [ExtractedTextTooLong] dès que le texte produit (cellule en cours
/// comprise) dépasse [maxChars] caractères (P2-742).
///
/// [surContenuNonLu] est appelé à chaque bloc sauté, pour que l'appelant le
/// signale : un contenu écarté ne l'est jamais en silence (règle 4). Les
/// données binaires ont leur propre rappel, [surBinaire] : ce sont des images
/// ou des objets, pas du texte écarté.
String extractOdtPlainText(String contentXml,
    {int maxChars = maxSafeExtractedChars,
    void Function()? surContenuNonLu,
    void Function()? surBinaire}) {
  final buffer = StringBuffer();
  // Contenu de la cellule de tableau courante (P2-65), comme pour le docx : la
  // rangée tient sur une ligne, cellules séparées par une tabulation.
  final cellule = StringBuffer();
  final imbriques = TableauxImbriques();
  var cursor = 0;
  var captureDepth = 0;
  var celluleDepth = 0;
  var repetition = 1;
  var tabsEnAttente = 0;
  var nonLuDepth = 0;
  // Paragraphes et titres ouverts : au-delà de zéro, un nouveau paragraphe est
  // celui d'une zone de texte, d'une forme ou d'une note (P2-1315).
  var paragraphes = 0;
  // Le texte produit finit par un blanc (ou le paragraphe commence) : un
  // `text:s` n'a alors rien à séparer.
  var blancAvant = true;
  // Image rencontrée depuis le dernier texte (P2-1339).
  var image = false;
  var dernier = '';

  for (final match in balisesXml(contentXml)) {
    if (captureDepth > 0 && nonLuDepth == 0) {
      final brut = contentXml.substring(cursor, match.start);
      verifieLongueur(
          brut,
          maxChars -
              buffer.length -
              imbriques.enAttente -
              (celluleDepth > 0 ? cellule.length : 0));
      final lu = _decodeXmlEntities(brut);
      if (lu.isNotEmpty) {
        if (image && !blancAvant && separeImage(dernier, lu)) {
          (celluleDepth > 0 ? cellule : buffer).write(' ');
        }
        image = false;
        dernier = lu[lu.length - 1];
        blancAvant = dernier.trim().isEmpty;
      }
      (celluleDepth > 0 ? cellule : buffer).write(lu);
    }

    final tag = match.group(0)!;
    final name = _tagName(tag);
    if (_blocsNonLus.contains(name)) {
      if (_isOpeningTag(tag)) {
        nonLuDepth++;
        (name == _donneesBinaires ? surBinaire : surContenuNonLu)?.call();
      } else if (_isClosingTag(tag) && nonLuDepth > 0) {
        nonLuDepth--;
      }
    }
    if (nonLuDepth > 0) {
      cursor = match.end;
      continue;
    }
    final saut = celluleDepth > 0 ? ' ' : '\n';
    if (_images.contains(name)) image = true;
    if (_paragraphEndTags.contains(name)) {
      // Début ou fin de paragraphe : une fin de ligne précède la suite.
      blancAvant = true;
      if (_isClosingTag(tag)) {
        if (paragraphes > 0) paragraphes--;
      } else {
        if (paragraphes > 0) {
          (celluleDepth > 0 ? cellule : buffer).write(saut);
        }
        if (_isOpeningTag(tag)) paragraphes++;
      }
    }
    if (_captureTags.contains(name)) {
      if (_isOpeningTag(tag)) {
        captureDepth++;
      } else if (_isClosingTag(tag)) {
        if (captureDepth > 0) captureDepth--;
        if (_paragraphEndTags.contains(name)) {
          (celluleDepth > 0 ? cellule : buffer).write(saut);
        }
      } else if (_paragraphEndTags.contains(name)) {
        // Paragraphe/titre auto-fermant (`<text:p/>`) : cas réel d'un
        // paragraphe vide généré par LibreOffice — ouverture et fermeture
        // atomiques, la ligne vide compte comme séparateur au même titre
        // qu'un `<text:p></text:p>`.
        (celluleDepth > 0 ? cellule : buffer).write(saut);
      }
    } else if (name == 'table:table-cell' ||
        name == 'table:covered-table-cell') {
      if (!tag.startsWith('</')) {
        final vide = tag.endsWith('/>');
        if (celluleDepth == 0) {
          // Tableau d'une zone de texte : la cellule est nettoyée de ses
          // blancs, la séparation se pose avant elle.
          if (paragraphes > 0) buffer.write('\n');
          buffer.write(imbriques.ouvreCelluleExterieure() ?? '');
          buffer.write('\t' * tabsEnAttente);
          tabsEnAttente = 0;
          cellule.clear();
          repetition = _colonnesRepetees(tag);
        } else {
          imbriques.ouvreCellule(cellule.length,
              vide: vide, colonnes: _colonnesRepetees(tag));
        }
        if (vide || name == 'table:covered-table-cell' && vide) {
          if (celluleDepth == 0) tabsEnAttente = repetition;
        } else {
          celluleDepth++;
        }
      } else if (celluleDepth > 0) {
        if (celluleDepth == 1) {
          if (!imbriques.reserve(cellule)) {
            buffer.write(cellule.toString().replaceAll(_blancs, ' ').trim());
          }
          tabsEnAttente = repetition;
        } else {
          imbriques.fermeCellule(cellule.length);
          cellule.write(' ');
        }
        celluleDepth--;
      }
    } else if (name == 'table:table-row' && tag.startsWith('</')) {
      if (celluleDepth > 0) {
        imbriques.fermeRangee();
        cellule.write(' ');
      } else {
        final liste = imbriques.finRangeeExterieure();
        if (liste != null) {
          buffer.write(liste);
        } else {
          buffer.write('\t' * (tabsEnAttente > 0 ? tabsEnAttente - 1 : 0));
        }
        buffer.write('\n');
        tabsEnAttente = 0;
      }
    } else if (name == 'table:table' && celluleDepth > 0) {
      if (_isOpeningTag(tag)) {
        imbriques.ouvreTableau(cellule.length);
      } else if (_isClosingTag(tag)) {
        imbriques.fermeTableau(cellule.length);
      }
    } else if (captureDepth > 0) {
      if (_isStandaloneTag(tag, 'text:tab')) {
        (celluleDepth > 0 ? cellule : buffer)
            .write(celluleDepth > 0 ? ' ' : '\t');
        blancAvant = true;
      } else if (_isStandaloneTag(tag, 'text:line-break')) {
        (celluleDepth > 0 ? cellule : buffer).write(saut);
        blancAvant = true;
      } else if (name == 'text:s' && !_isClosingTag(tag) && !blancAvant) {
        (celluleDepth > 0 ? cellule : buffer).write(' ');
        blancAvant = true;
      }
    }

    final enCours = celluleDepth > 0 ? cellule.length : 0;
    if (buffer.length + enCours + imbriques.enAttente > maxChars) {
      throw const ExtractedTextTooLong();
    }

    cursor = match.end;
  }

  // Rangée jamais fermée : le texte gardé en réserve n'est pas perdu.
  buffer.write(imbriques.finRangeeExterieure() ?? '');
  return buffer.toString();
}

/// Colonnes que répète une cellule (`table:number-columns-repeated`), 64 au plus.
int _colonnesRepetees(String tag) {
  final n = int.tryParse(
      RegExp(r'table:number-columns-repeated="(\d+)"').firstMatch(tag)?[1] ??
          '');
  return n != null && n > 1 ? (n > 64 ? 64 : n) : 1;
}

/// Blancs d'ASCII seuls (pas l'espace insécable : une cellule garde les siennes).
final RegExp _blancs = RegExp(r'[ \t\r\n]+');

bool _isOpeningTag(String tag) => !tag.startsWith('</') && !tag.endsWith('/>');

bool _isClosingTag(String tag) => tag.startsWith('</');

/// Balise vide (`<text:tab/>`, éventuellement avec attributs), jamais une
/// balise fermante.
bool _isStandaloneTag(String tag, String name) =>
    !tag.startsWith('</') && tag.endsWith('/>') && _tagName(tag) == name;

String _tagName(String tag) {
  var s = tag.startsWith('</') ? tag.substring(2) : tag.substring(1);
  if (s.endsWith('/>')) {
    s = s.substring(0, s.length - 2);
  } else if (s.endsWith('>')) {
    s = s.substring(0, s.length - 1);
  }
  final boundary = s.indexOf(RegExp(r'[\s/]'));
  return (boundary == -1 ? s : s.substring(0, boundary)).trim();
}

String _decodeXmlEntities(String text) {
  if (!text.contains('&')) return text;
  return text.replaceAllMapped(_entityPattern, (match) {
    final token = match.group(1)!;
    switch (token) {
      case 'amp':
        return '&';
      case 'lt':
        return '<';
      case 'gt':
        return '>';
      case 'quot':
        return '"';
      case 'apos':
        return "'";
    }
    if (token.startsWith('#x') || token.startsWith('#X')) {
      return String.fromCharCode(int.parse(token.substring(2), radix: 16));
    }
    return String.fromCharCode(int.parse(token.substring(1)));
  });
}
