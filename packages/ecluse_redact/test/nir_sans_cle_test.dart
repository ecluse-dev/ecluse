import 'package:ecluse_core/ecluse_core.dart';
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1539 : un NIR recopié sans sa clé partait en clair derrière « NIR : ».
/// Numéros inventés, fabriqués champ par champ.
String _nir13(int graine, {bool corse = false}) {
  String n(int v, int l) => v.toString().padLeft(l, '0');
  final dep = corse ? (graine.isEven ? '2A' : '2B') : n(30 + graine % 60, 2);
  return '${1 + graine % 2}${n(graine % 100, 2)}${n(1 + graine % 12, 2)}$dep'
      '${n(1 + graine * 37 % 990, 3)}${n(1 + graine * 53 % 990, 3)}';
}

String _groupes(String n) => [
      n.substring(0, 1),
      n.substring(1, 3),
      n.substring(3, 5),
      n.substring(5, 7),
      n.substring(7, 10),
      n.substring(10),
    ].join(' ');

void main() {
  final numeros = [
    for (var i = 1; i <= 6; i++) _nir13(i * 17, corse: i.isEven),
  ];
  final gabarits = <String, String Function(String)>{
    'NIR :': (x) => 'NIR : $x',
    'collé': (x) => 'NIR$x',
    'colonne NIR': (x) => 'Nom;NIR\nZorbavel;$x\n',
    'colonne N° SS': (x) => 'Nom\tN° SS\nZorbavel\t$x\n',
    'N° SS': (x) => 'N° SS : $x.',
    'sécurité sociale': (x) => 'Sécurité sociale : $x',
    'n° d’assuré': (x) => 'N° d’assuré $x',
    'libellé à la ligne': (x) => 'NIR\n$x',
  };
  final ecritures = <String, String Function(String)>{
    'collée': (n) => n,
    'groupée': _groupes,
    'entre parenthèses': (n) => '($n)',
  };

  for (final g in gabarits.entries) {
    for (final e in ecritures.entries) {
      test('masqué : ${g.key}, ${e.key}', () async {
        for (final n in numeros) {
          final r = await Ecluse.redact(g.value(e.value(n)));
          expect(r.maskedText, isNot(matches(RegExp(r'\d{3}'))),
              reason: r.maskedText);
          expect(r.entities.map((x) => x.type), contains(EntityType.nir));
        }
      });
    }
  }

  test('positions : l’empan couvre le numéro, sans le libellé', () async {
    final n = numeros.first;
    final r = await Ecluse.redact('NIR : $n reçu.');
    final nir = r.entities.single;
    expect((nir.start, nir.end), (6, 6 + n.length));
  });

  test('signalé à vérifier, sans la valeur', () async {
    final n = numeros.first;
    final r = await Ecluse.redact('NIR : $n');
    expect(r.warnings.join(' '), contains('à vérifier'));
    expect(r.warnings.join(' '), isNot(contains(n)));
  });

  test('inchangés : treize chiffres d’un autre objet', () async {
    for (final n in numeros) {
      final chiffres = n.replaceAll(RegExp('[AB]'), '0');
      for (final texte in [
        'Code EAN : $chiffres',
        'Référence $chiffres reçue.',
        'Nom;Code\nZorbavel;$chiffres\n',
      ]) {
        final r = await Ecluse.redact(texte);
        expect(r.entities.map((x) => x.type), isNot(contains(EntityType.nir)),
            reason: texte);
      }
    }
  });

  test('inchangés : un libellé sans numéro', () async {
    for (final texte in [
      'NIR : non communiqué',
      'Sécurité sociale : 1 850,00 €',
      'N° SS : voir la pièce jointe',
    ]) {
      expect((await Ecluse.redact(texte)).maskedText, texte);
    }
  });
}
