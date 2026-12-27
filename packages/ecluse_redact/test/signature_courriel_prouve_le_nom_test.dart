// P2-1330 (F1 de P2-1326) : dans une signature, « prénom.nom@ » prouve le nom
// écrit à côté. Noms et adresses inventés.
import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// Prénoms inventés, absents des listes.
const _prenoms = ['Zorwan', 'Tailyzz', 'Briqel', 'Noussyr', 'Kovaëlle'];

/// 100 patronymes inventés, construits par syllabes.
final List<String> _noms = [
  for (final a in ['Vaur', 'Kerv', 'Quorv', 'Brisv'])
    for (final b in ['a', 'e', 'i', 'o', 'u'])
      for (final c in ['lec', 'vault', 'nec', 'dron', 'quet']) '$a$b$c',
];

Future<String> _masque(String t) async => (await Ecluse.redact(t)).maskedText;

String _signature(int i, String ligne, String prenom, String nom) =>
    'Cordialement\n\n$ligne\nAssistante sociale\n06 39 98 00 01\n'
            '${prenom.toLowerCase()}.${nom.toLowerCase()}@exemple.fr'
        .replaceAll('ë', 'e');

void main() {
  test('« Prénom NOM » et « NOM, Prénom » prouvés par le courriel', () async {
    final restes = <int>[];
    for (var i = 0; i < _noms.length; i++) {
      final p = _prenoms[i % _prenoms.length];
      final n = _noms[i];
      final ligne =
          i.isEven ? '$p ${n.toUpperCase()}' : '${n.toUpperCase()}, $p';
      final sortie = await _masque(_signature(i, ligne, p, n));
      if (sortie.contains(p) || sortie.contains(n.toUpperCase())) {
        restes.add(i);
      }
    }
    expect(restes, isEmpty);
  });

  test('prénom reconnu : casse ordinaire, initiale, nom à la ligne', () async {
    for (final ligne in ['Julie Quorvalec', 'Quorvalec\nJulie']) {
      final sortie = await _masque(_signature(0, ligne, 'Julie', 'Quorvalec'));
      expect(sortie, isNot(contains('Quorvalec')), reason: ligne);
      expect(sortie, isNot(contains('Julie')), reason: ligne);
    }
    final initiale =
        await _masque(_signature(0, 'J. Quorvalec', 'Julie', 'Quorvalec'));
    expect(initiale, isNot(contains('Quorvalec')));
  });

  test('adresses de service : rien de plus n\'est masqué', () async {
    for (final (a, b) in [
      ('Accueil', 'Secrétariat'),
      ('Contact', 'RH'),
      ('Direction', 'Générale'),
      ('Carte', 'Grise'),
      ('Loto', 'Annuel'),
      ('France', 'Travail'),
    ]) {
      final adresse = '${a.toLowerCase()}.${b.toLowerCase()}@exemple.fr'
          .replaceAll('é', 'e');
      final sortie = await _masque('Horaires du $a $b : lundi.\n$adresse');
      expect(sortie, contains('$a $b'), reason: adresse);
    }
  });

  test('une seule partie, ou deux mots éloignés, ne prouvent rien', () async {
    for (final texte in [
      'Le dossier Quorvalec est classé.\nzorwan.quorvalec@exemple.fr',
      'Le Zorwan est prêt. Voir Quorvalec.\nzorwan.quorvalec@exemple.fr',
    ]) {
      final sortie = await _masque(texte);
      expect(sortie, contains('Quorvalec'), reason: texte);
    }
  });

  // Sonde de #1950 : le mot à la place du prénom est un mot courant.
  for (final t in [
    'Carte SCOLAIRE⏎carte.scolaire@exemple.fr',
    'Portage REPAS⏎portage.repas@exemple.fr',
    'Objets TROUVÉS⏎objets.trouves@exemple.fr',
    'La BRESSE⏎la.bresse@exemple.fr',
    'Semaine BLEUE⏎semaine.bleue@exemple.fr',
    'Prénom NOM⏎prenom.nom@exemple.fr',
  ]) {
    test('adresse de service : $t', () async {
      final texte = t.replaceAll('⏎', '\n');
      final r = await Ecluse.redact(texte);
      expect(r.maskedText.split('\n').first, texte.split('\n').first);
    });
  }

  test('« J. Nom » au tout début du texte', () async {
    final r = await Ecluse.redact('(J. Quorvalec)\njulie.quorvalec@exemple.fr');
    expect(r.maskedText, isNot(contains('Quorvalec')));
  });
}
