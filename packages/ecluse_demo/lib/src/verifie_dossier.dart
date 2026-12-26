import 'dart:convert';
import 'dart:io';

import 'package:ecluse_audit/ecluse_audit.dart';

/// Vérification d'un dossier de preuve **extrait** (P2-1230, mesure
/// `agent/specs/P2-1215.md`) : le destinataire n'avait aucun moyen de le
/// relire sans écrire ce code lui-même, et une relecture naïve acceptait une
/// clé JSON en double.
///
/// Ce que cela montre : les pièces concordent entre elles et avec le
/// `LISEZ-MOI.txt`. Ce que cela ne montre pas : [limitesDeLaVerification].
///
/// Aucun refus ne recopie une ligne, une valeur, une clé ou un chemin : le
/// dossier reçu est une entrée non sûre.
const limitesDeLaVerification =
    'Ce contrôle n\'est pas une signature : qui réécrit les pièces et le '
    'LISEZ-MOI.txt ensemble le passe (journal raccourci, compte modifié puis '
    'rechaîné, dossier d\'une autre session). Du LISEZ-MOI.txt, seuls le '
    'nombre d\'entrées, les empreintes et le dernier hachage sont vérifiés, pas '
    'ses autres phrases. Aucun autre fichier du dossier n\'est lu.';

const _nomLisezMoi = 'LISEZ-MOI.txt';
const _nomJournal = 'journal-audit.jsonl';
const _piecesHachees = [
  'rapport-dpo.html',
  'export-aipd-imprimable.html',
  _nomJournal,
];
const _toutesLesPieces = [_nomLisezMoi, ..._piecesHachees];

/// Au-delà, une pièce n'est pas lue : celles d'une session de démonstration
/// pèsent quelques dizaines de kilooctets.
const _tailleMaximale = 32 * 1024 * 1024;

/// Résultat : [refus] est nul quand le dossier est cohérent.
typedef Verification = ({String? refus, int entrees});

final class _Refus implements Exception {
  const _Refus(this.motif);
  final String motif;
}

/// [pieces] : nom de fichier → octets.
Verification verifieDossier(Map<String, List<int>> pieces) {
  try {
    return (refus: null, entrees: _verifie(pieces));
  } on _Refus catch (r) {
    return (refus: r.motif, entrees: 0);
  }
}

int _verifie(Map<String, List<int>> pieces) {
  for (final nom in _toutesLesPieces) {
    if (!pieces.containsKey(nom)) throw _Refus('pièce absente : $nom');
  }

  final String lisezMoi;
  try {
    lisezMoi = utf8.decode(pieces[_nomLisezMoi]!);
  } on FormatException {
    throw const _Refus('$_nomLisezMoi : ce n\'est pas de l\'UTF-8');
  }
  final lignes = const LineSplitter().convert(lisezMoi);

  // Chaque donnée lue doit figurer une fois et une seule : une seconde ligne
  // ajoutée dirait au lecteur autre chose que ce qui est contrôlé.
  String unique(RegExp motif, String quoi) {
    final trouves = [for (final l in lignes) ...motif.allMatches(l)];
    if (trouves.length != 1) {
      throw _Refus('$_nomLisezMoi : $quoi, ligne absente ou en double');
    }
    return trouves.single[1]!;
  }

  final annonce = unique(
      RegExp(r'^Entrées du journal d.audit de cette session : (\d{1,9})\b'),
      'nombre d\'entrées');
  final dernier = unique(
      RegExp(r'^Dernier hachage du journal : ([0-9a-f]{64}|aucun)\.$'),
      'dernier hachage');
  final empreintes = {
    for (final nom in _piecesHachees)
      nom: unique(RegExp('^([0-9a-f]{64})  ${RegExp.escape(nom)}\$'),
          'empreinte de $nom'),
  };

  final entrees = _litJournal(pieces[_nomJournal]!);
  if (entrees.length != int.parse(annonce)) {
    throw const _Refus(
        'le nombre d\'entrées du journal ne concorde pas avec le $_nomLisezMoi');
  }
  if ((entrees.isEmpty ? 'aucun' : entrees.last.hash) != dernier) {
    throw const _Refus(
        'le dernier hachage du journal ne concorde pas avec le $_nomLisezMoi');
  }
  for (final nom in _piecesHachees) {
    if (empreinteSha256(pieces[nom]!) != empreintes[nom]) {
      throw _Refus('empreinte de $nom différente de celle du $_nomLisezMoi');
    }
  }
  return entrees.length;
}

List<AuditEntry> _litJournal(List<int> octets) {
  final String texte;
  try {
    texte = utf8.decode(octets);
  } on FormatException {
    throw const _Refus('journal : ce n\'est pas de l\'UTF-8');
  }
  if (texte.isEmpty) return const [];
  if (!texte.endsWith('\n')) {
    throw const _Refus('journal : dernier saut de ligne absent ou remplacé');
  }
  final entrees = <AuditEntry>[];
  final lignes = texte.substring(0, texte.length - 1).split('\n');
  for (final (i, ligne) in lignes.indexed) {
    final AuditEntry entree;
    final String canonique;
    try {
      entree = AuditEntry.fromJson(jsonDecode(ligne) as Map<String, Object?>);
      canonique = entree.toCanonicalJson();
    } catch (_) {
      // Le message de l'erreur recopierait la ligne : il est abandonné.
      throw _Refus('journal, ligne ${i + 1} : illisible');
    }
    // Une clé en double, retirée ou réordonnée donne la même entrée lue mais
    // pas la même ligne : `jsonDecode` garde la dernière copie sans le dire.
    if (canonique != ligne) {
      throw _Refus('journal, ligne ${i + 1} : forme non canonique');
    }
    entrees.add(entree);
  }
  if (AuditVerifier.verify(entrees) is AuditBroken) {
    throw const _Refus('journal : chaîne rompue');
  }
  try {
    AuditExporter.agrege(entrees, seuil: 1);
  } catch (_) {
    // Seul refus connu ici : un horodatage illisible. Rien d'autre ne doit
    // remonter en trace, elle pourrait recopier le journal.
    throw const _Refus('journal : horodatage illisible');
  }
  return entrees;
}

/// Corps de `bin/verifie_dossier.dart`. Code de retour : 0 cohérent, 1 refusé,
/// 64 mauvais usage.
int commandeVerifieDossier(List<String> args, {required StringSink sortie}) {
  if (args.length != 1 || !Directory(args.single).existsSync()) {
    sortie.writeln('Usage : dart run ecluse_demo:verifie_dossier <dossier où '
        'l\'archive du dossier de preuve a été extraite>');
    return 64;
  }
  final pieces = <String, List<int>>{};
  for (final nom in _toutesLesPieces) {
    final fichier = File('${args.single}/$nom');
    try {
      if (!fichier.existsSync()) continue;
      if (fichier.lengthSync() > _tailleMaximale) {
        sortie.writeln('REFUSÉ : pièce trop grosse : $nom');
        return 1;
      }
      pieces[nom] = fichier.readAsBytesSync();
    } on FileSystemException {
      // Son message porte le chemin local.
      sortie.writeln('REFUSÉ : pièce illisible : $nom');
      return 1;
    }
  }
  final r = verifieDossier(pieces);
  if (r.refus != null) {
    sortie.writeln('REFUSÉ : ${r.refus}');
    return 1;
  }
  sortie
    ..writeln('Dossier cohérent : ${r.entrees} '
        '${r.entrees > 1 ? 'entrées' : 'entrée'} de journal, chaîne intacte, '
        'empreintes conformes au $_nomLisezMoi.')
    ..writeln(limitesDeLaVerification);
  return 0;
}
