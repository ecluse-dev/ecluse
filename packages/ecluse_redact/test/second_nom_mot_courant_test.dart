// P2-1274 : derrière « Salariée : Prénom Nom », un médicament, un logiciel ou
// une étiquette n'est pas un second nom. Noms inventés.
import 'dart:convert';
import 'dart:io';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Témoins de la sonde de #1842, absents des trois fichiers de l'Insee.
const _lisibles = [
  'Urgent', 'Cordialement', 'Efferalgan', 'Kardégic', 'Lovenox', 'Tercian', //
  'Loxapac', 'Seresta', 'Xanax', 'Forlax', 'Skenan', 'Risperdal', 'Lasilix', //
  'Octime', 'Chorus', 'Netsoins', 'Teams', 'Outlook', 'Doctolib', 'Pronote', //
  'Cardiologie', 'Accueil', 'Matr', 'Gsm', 'Ddn', 'Affectation', //
];

/// Témoins de la sonde qui sont aussi des noms : ils restent masqués.
const _masques = ['Lundi', 'Samedi', 'Merci', 'Port', 'Chambre', 'Poste'];

final List<String Function(String m)> _formes = [
  (m) => 'Salarié : Julie Kervadec $m.',
  (m) => 'Signalée par Julie Kervadec $m\nRAS',
  (m) => 'Vu par Julie Kervadec $m, rien à noter',
  (m) => 'Salarié : Julie Kervadec $m     08h00',
  (m) => 'SALARIÉE : Julie de Kervadec $m; RAS',
];

Future<String> _masque(String t) async => (await Ecluse.redact(t)).maskedText;

Set<String> _colonneInsee(String fichier) {
  final octets = File('../ecluse_reference/assets/$fichier').readAsBytesSync();
  return {
    for (final ligne
        in const LineSplitter().convert(utf8.decode(gzip.decode(octets))))
      _plie(ligne.split('\t').first.trim()),
  };
}

String _plie(String mot) => mot
    .toLowerCase()
    .replaceAll(RegExp('[éèêë]'), 'e')
    .replaceAll(RegExp('[àâä]'), 'a')
    .replaceAll(RegExp('[îï]'), 'i')
    .replaceAll(RegExp('[ôö]'), 'o')
    .replaceAll(RegExp('[ûùü]'), 'u')
    .replaceAll('ç', 'c');

void main() {
  test('les témoins lisibles sont absents des trois fichiers de l\'Insee', () {
    final insee = {
      ..._colonneInsee('patronymes_effectifs.tsv.gz'),
      ..._colonneInsee('first_names_effectifs.tsv.gz'),
      ..._colonneInsee('first_names.txt.gz'),
    };
    expect(_lisibles.where((m) => insee.contains(_plie(m))), isEmpty);
  });

  test('un mot absent de l\'Insee et connu comme courant reste lisible',
      () async {
    final masques = <String>[];
    for (final mot in _lisibles) {
      for (final forme in _formes) {
        final sortie = await _masque(forme(mot));
        expect(sortie, isNot(contains('Kervadec')));
        if (!sortie.contains(mot)) masques.add(forme(mot));
      }
    }
    expect(masques, isEmpty);
  });

  test('un témoin qui est aussi un nom reste masqué', () async {
    for (final mot in _masques) {
      final sortie = await _masque('Salarié : Julie Kervadec $mot.');
      expect(sortie, isNot(contains(mot)));
    }
  });

  test('un second nom inventé reste masqué', () async {
    for (final nom in const [
      'Brisvel',
      'Quorvaux',
      'Drouvequet',
      'Zervadron'
    ]) {
      for (final forme in _formes) {
        expect(await _masque(forme(nom)), isNot(contains(nom)));
      }
    }
  });
}
