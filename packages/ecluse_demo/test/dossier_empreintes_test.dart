import 'dart:convert';
import 'dart:typed_data';

import 'package:ecluse_audit/ecluse_audit.dart';
import 'package:ecluse_demo/src/session_audit.dart';
import 'package:test/test.dart';

/// P2-1244 (mesure P2-1215) : les pièces du dossier de preuve sont liées au
/// `LISEZ-MOI.txt` par leur empreinte SHA-256, le journal aussi par son
/// dernier hachage. Données synthétiques : des comptes par type seulement.
const _pieces = [
  'rapport-dpo.html',
  'export-aipd-imprimable.html',
  'journal-audit.jsonl',
];

/// Contenu d'une archive « stored » : en-têtes locaux lus à la suite.
Map<String, Uint8List> _lit(Uint8List zip) {
  final d = ByteData.sublistView(zip);
  final sortie = <String, Uint8List>{};
  var p = 0;
  while (d.getUint32(p, Endian.little) == 0x04034b50) {
    final taille = d.getUint32(p + 18, Endian.little);
    final lNom = d.getUint16(p + 26, Endian.little);
    final debut = p + 30 + lNom + d.getUint16(p + 28, Endian.little);
    sortie[utf8.decode(zip.sublist(p + 30, p + 30 + lNom))] =
        zip.sublist(debut, debut + taille);
    p = debut + taille;
  }
  return sortie;
}

/// Ce que le destinataire contrôle à la main : les lignes du `LISEZ-MOI` qui
/// ne concordent pas avec les pièces reçues. Vide quand tout concorde.
List<String> _contradictions(Map<String, Uint8List> dossier) {
  final lisezMoi = utf8.decode(dossier['LISEZ-MOI.txt']!);
  final lignes = const LineSplitter().convert(lisezMoi);
  final journal = const LineSplitter()
      .convert(utf8.decode(dossier['journal-audit.jsonl']!));
  final dernier = journal.isEmpty
      ? 'aucun'
      : (jsonDecode(journal.last) as Map<String, Object?>)['hash'];
  return [
    for (final nom in _pieces)
      if (!lignes.contains('${empreinteSha256(dossier[nom]!)}  $nom')) nom,
    if (!lisezMoi.contains('Dernier hachage du journal : $dernier.'))
      'dernier hachage',
    if (!lisezMoi.contains('Entrées du journal d\'audit de cette session : '
        '${journal.length}'))
      'nombre d\'entrées',
  ];
}

Future<SessionAudit> _session(int graine, {bool envois = true}) async {
  var t = DateTime.utc(2026, 12, 26, 3, graine);
  final s = SessionAudit(
      simulee: false, horloge: () => t = t.add(const Duration(minutes: 1)));
  if (envois) {
    // Même nombre d'entrées des deux côtés : seul le contenu diffère.
    const moteur = 'ecluse_redact 0.2.0 [nir,iban]';
    await s.journal
        .enregistrerMasquage(moteur: moteur, comptes: {'nom': 1 + graine});
    await s.journal.enregistrerRefusSecrets(moteur: moteur, nombre: 1 + graine);
  }
  return s;
}

void main() {
  test('dossier tel quel : aucune contradiction, et pas une signature',
      () async {
    final dossier = _lit((await _session(0)).dossierDePreuve());
    expect(_contradictions(dossier), isEmpty);
    expect(utf8.decode(dossier['LISEZ-MOI.txt']!),
        contains('Ces empreintes ne sont pas une signature'));
  });

  test('avant tout envoi : aucun dernier hachage, et le dossier concorde',
      () async {
    final dossier = _lit((await _session(0, envois: false)).dossierDePreuve());
    expect(_contradictions(dossier), isEmpty);
  });

  test('toute pièce échangée entre deux sessions contredit le LISEZ-MOI',
      () async {
    final a = _lit((await _session(0)).dossierDePreuve());
    final b = _lit((await _session(1)).dossierDePreuve());
    expect(a.keys.toSet(), {'LISEZ-MOI.txt', ..._pieces});
    for (final nom in a.keys) {
      expect(a[nom], isNot(b[nom]), reason: 'banc : $nom doit différer');
      expect(_contradictions({...a, nom: b[nom]!}), isNotEmpty, reason: nom);
    }
  });

  test('journal coupé entre deux entrées : le LISEZ-MOI le contredit',
      () async {
    final a = _lit((await _session(0)).dossierDePreuve());
    final lignes =
        const LineSplitter().convert(utf8.decode(a['journal-audit.jsonl']!));
    final coupe = utf8.encode('${lignes.first}\n');
    expect(
        _contradictions({...a, 'journal-audit.jsonl': coupe}),
        containsAll(
            ['journal-audit.jsonl', 'dernier hachage', 'nombre d\'entrées']));
  });
}
