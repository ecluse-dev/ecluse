/// Garde-fous communs aux extracteurs XML (`.docx`, `.odt`, `.xlsx`) : tout contenu
/// que le micro-extracteur ne sait pas lire fidèlement est **refusé avec un
/// motif**, jamais rendu comme un texte vide ou partiel (règle n°4 de
/// `CLAUDE.md`).
library;

/// Refuse un document dont l'espace de noms principal est déclaré avec un
/// autre préfixe que celui que lit l'extracteur (`ns0:` de python-docx,
/// espace de noms par défaut…). Sans cela l'extracteur ne reconnaît aucune
/// balise et renvoie un texte vide sans erreur.
///
/// [expectedPrefix] nul : l'extracteur attend l'espace de noms par défaut,
/// sans préfixe (`.xlsx`).
///
/// Renvoie le motif de refus, ou `null` si le document est lisible.
String? namespacePrefixRefusal(
  String xml, {
  required String namespace,
  required String? expectedPrefix,
  required String format,
}) {
  final ns = RegExp.escape(namespace);
  final declarations =
      RegExp('xmlns(?::([A-Za-z_][\\w.-]*))?\\s*=\\s*["\']$ns["\']')
          .allMatches(xml);
  for (final d in declarations) {
    final prefix = d.group(1);
    if (prefix != expectedPrefix) {
      // Le préfixe lu est choisi par l'auteur du fichier et peut porter une
      // donnée (P2-697, constat 2 de P2-691) : il n'est jamais recopié, seul
      // le préfixe attendu l'est.
      final found =
          prefix == null ? 'un espace de noms par défaut' : 'un autre préfixe';
      return 'Document $format refusé : espace de noms XML déclaré avec '
          '$found au lieu ${expectedPrefix == null ? "de l'espace de noms par défaut" : 'du préfixe « $expectedPrefix: »'} attendu '
          '(préfixe non géré, le texte ne serait pas lu).';
    }
  }
  return null;
}

/// Refuse les constructions XML que l'extracteur ne sait pas lire.
String? unsupportedXmlRefusal(String xml, {required String format}) {
  if (xml.contains('<![CDATA[')) {
    return 'Document $format refusé : section CDATA non gérée (le texte ne '
        'serait pas lu).';
  }
  // Une entité déclarée n'est jamais remplacée par l'extracteur : le texte
  // porterait « &e; » et son contenu manquerait sans signal (P2-733). Dans un
  // texte, « < » s'écrit `&lt;` : la séquence ne peut pas y figurer telle quelle.
  if (xml.contains('<!ENTITY')) {
    return 'Document $format refusé : entité XML déclarée dans le document '
        '(son contenu ne serait pas lu).';
  }
  return null;
}

/// `true` si les balises de [xml] s'emboîtent correctement : chaque balise
/// ouvrante a sa fermante, dans l'ordre, et rien n'est coupé (balise,
/// commentaire, instruction de traitement, déclaration).
///
/// Pourquoi (P2-670, constat de P2-663) : le micro-extracteur lit les
/// balises une à une sans vérifier leur structure. Un `document.xml` tronqué
/// dans un ZIP sain rendait donc le début du texte, ou un texte vide, sans
/// aucun signal : la fin du document n'était ni lue ni masquée, et
/// l'utilisateur la croyait traitée (règle 4).
///
/// Volontairement plus étroit qu'un analyseur XML : plusieurs éléments au
/// premier niveau restent admis (fragments) et les entités ne sont pas
/// vérifiées ici. Balayage linéaire, sans expression régulière qui revienne
/// en arrière (cf. P2-79, P2-429) : chaque caractère est lu une fois.
bool xmlEquilibre(String xml) {
  final pile = <String>[];
  var i = 0;
  final n = xml.length;
  while (true) {
    final lt = xml.indexOf('<', i);
    if (lt < 0) return pile.isEmpty;
    if (xml.startsWith('<!--', lt)) {
      final fin = xml.indexOf('-->', lt + 4);
      if (fin < 0) return false;
      i = fin + 3;
    } else if (xml.startsWith('<?', lt)) {
      final fin = xml.indexOf('?>', lt + 2);
      if (fin < 0) return false;
      i = fin + 2;
    } else if (xml.startsWith('<![CDATA[', lt)) {
      final fin = xml.indexOf(']]>', lt + 9);
      if (fin < 0) return false;
      i = fin + 3;
    } else if (xml.startsWith('<!', lt)) {
      // Déclaration (`<!DOCTYPE … [ … ]>`) : guillemets et crochets suivis.
      final fin = finDeclaration(xml, lt + 2);
      if (fin < 0) return false;
      i = fin + 1;
    } else {
      final fin = finBalise(xml, lt + 1);
      if (fin < 0) return false;
      final fermante = lt + 1 < n && xml.codeUnitAt(lt + 1) == 0x2F; // '/'
      final vide = xml.codeUnitAt(fin - 1) == 0x2F;
      final debutNom = fermante ? lt + 2 : lt + 1;
      var finNom = debutNom;
      while (finNom < fin && !_separeNom(xml.codeUnitAt(finNom))) {
        finNom++;
      }
      if (finNom == debutNom) return false;
      final nom = xml.substring(debutNom, finNom);
      if (fermante) {
        if (pile.isEmpty || pile.removeLast() != nom) return false;
      } else if (!vide) {
        pile.add(nom);
      }
      i = fin + 1;
    }
  }
}

/// Position du `>` qui ferme une balise ouverte en [debut], hors guillemets ;
/// `-1` si la balise est coupée ou contient un `<` hors guillemets.
int finBalise(String xml, int debut) {
  int? guillemet;
  for (var j = debut; j < xml.length; j++) {
    final c = xml.codeUnitAt(j);
    if (guillemet != null) {
      if (c == guillemet) guillemet = null;
    } else if (c == 0x22 || c == 0x27) {
      guillemet = c;
    } else if (c == 0x3E) {
      return j;
    } else if (c == 0x3C) {
      return -1;
    }
  }
  return -1;
}

/// Position du `>` qui ferme une déclaration `<!…>`, en sautant les
/// guillemets et le sous-ensemble interne entre crochets ; `-1` si coupée.
int finDeclaration(String xml, int debut) {
  int? guillemet;
  var crochets = 0;
  for (var j = debut; j < xml.length; j++) {
    final c = xml.codeUnitAt(j);
    if (guillemet != null) {
      if (c == guillemet) guillemet = null;
    } else if (c == 0x22 || c == 0x27) {
      guillemet = c;
    } else if (c == 0x5B) {
      crochets++;
    } else if (c == 0x5D) {
      crochets--;
    } else if (c == 0x3E && crochets <= 0) {
      return j;
    }
  }
  return -1;
}

/// Fin d'un nom de balise : blanc, `/` ou `>`.
bool _separeNom(int c) =>
    c == 0x20 || c == 0x09 || c == 0x0A || c == 0x0D || c == 0x2F || c == 0x3E;
