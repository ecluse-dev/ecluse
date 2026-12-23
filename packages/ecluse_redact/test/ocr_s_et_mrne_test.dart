import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

// P2-916 : texte sorti d'un OCR. NIR lu avec « S » pour 5, et « Mrne » pour
// « Mme ». Données synthétiques, graine 42, 200 cas par forme.

/// NIR inventé, à clé calculée, qui contient au moins un « 5 ».
String _nir(Random r) {
  String n(int max, int l) => '${1 + r.nextInt(max)}'.padLeft(l, '0');
  while (true) {
    final b = '${1 + r.nextInt(2)}${50 + r.nextInt(40)}${n(12, 2)}25'
        '${n(999, 3)}${n(999, 3)}';
    final k = '${97 - int.parse(b) % 97}'.padLeft(2, '0');
    final v = '${b[0]} ${b.substring(1, 3)} ${b.substring(3, 5)} '
        '${b.substring(5, 7)} ${b.substring(7, 10)} ${b.substring(10)} $k';
    if (v.contains('5')) return v;
  }
}

/// Remplace un « 5 » tiré au sort par « S ».
String _abime(Random r, String v) {
  final positions = [
    for (var i = 0; i < v.length; i++)
      if (v[i] == '5') i
  ];
  final i = positions[r.nextInt(positions.length)];
  return v.replaceRange(i, i + 1, 'S');
}

const _noms = [
  'Zorglub', 'Brisemotte', 'Quibrelot', 'Vasperlac', 'Seurdru', 'Brilmon', //
];

Future<String> _masque(String texte) async {
  final r = await Ecluse.redact(texte);
  expect(Ecluse.restore(r.maskedText, r.mapping), texte);
  return r.maskedText;
}

void main() {
  for (final (nom, avant, apres) in [
    ('NIR avec libellé', 'NIR : ', '.'),
    ('NIR sans libellé', '', '.'),
    ('NIR au fil du texte', 'Dossier de sortie, ', ' à vérifier.'),
  ]) {
    test('$nom, un « S » pour un 5 : 0 en clair sur 200', () async {
      final r = Random(42);
      var clair = 0;
      for (var i = 0; i < 200; i++) {
        final v = _abime(r, _nir(r));
        if (await _masque('$avant$v$apres') != '$avant[NIR_1]$apres') clair++;
      }
      expect(clair, 0);
    });
  }

  test('clé fausse une fois « S » relu : pas un NIR', () async {
    // Clé juste : 1 85 05 25 123 456 xx ; on en écrit une autre.
    const base = '185052512345';
    final juste = 97 - int.parse('${base}6') % 97;
    final fausse = '${juste % 97 + 1}'.padLeft(2, '0');
    final texte = 'Référence 1 8S 05 25 123 456 $fausse.';
    expect(await _masque(texte), isNot(contains('[NIR')));
  });

  for (final (nom, avant, apres) in [
    ('« Mrne Nom est arrivée. »', '', ' est arrivée.'),
    ('« Appel de Mrne Nom »', 'Appel de ', ''),
    ('« Sortie de Mrne Nom prévue. »', 'Sortie de ', ' prévue.'),
  ]) {
    test('$nom : 0 en clair sur 200', () async {
      final r = Random(42);
      var clair = 0;
      for (var i = 0; i < 200; i++) {
        final n = _noms[r.nextInt(_noms.length)];
        if ((await _masque('${avant}Mrne $n$apres')).contains(n)) clair++;
      }
      expect(clair, 0);
    });
  }

  test('« Mrne » est masquée avec le nom, comme « Mme »', () async {
    expect(await _masque('Mrne Vasperlac est là.'),
        (await _masque('Mme Vasperlac est là.')));
  });

  // Le différentiel de la première version : traiter « Mrne » comme une
  // civilité dans la lecture existante découvrait un nom voisin.
  group('« Mrne » ne découvre rien de ce qui était masqué', () {
    for (final (texte, secret) in [
      ('Jean Vasperlac-Mrne Vasperlac', 'Jean'),
      ('demain-Mrne.Jean Vasperlac', 'Jean'),
      ('Mrne Vasperlac NIR\u00A0Jean Vasperlac, demain', 'Jean'),
      ('RPPS\tMrne Vasperlac\u00A0Mme Seurdru O6 39 98 41 27', 'Seurdru'),
      (
        '1 71 O7 25 997 740 81.Mme Seurdru - Mrne Jean Vasperlac Jean Vasperlac',
        'Vasperlac'
      ),
    ]) {
      test(texte.replaceAll('\t', '⇥'), () async {
        expect(await _masque(texte), isNot(contains(secret)));
      });
    }
  });

  group('témoins intacts', () {
    for (final texte in [
      'Référence 1S 05 25 en attente.',
      'Lot S5 12 34 reçu.',
      'Salle S 5, poste 12 45.',
      'Le bus S15 passe à 5 h.',
      'Code article 5S 5S 5S 5S 5S.',
      'Semaine S45 : 15 présents.',
      'Le mot Mrne ne désigne personne ici.',
      'Mrne est mal lu.',
    ]) {
      test(texte, () async => expect(await _masque(texte), texte));
    }
  });
}
