import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-483 (mesure P2-477, #836) : un sigle de fonction en capitales après un
/// article élidé (« L'AMP Sophie Brunet », « Hier, l'AES Nora Hérisson ») ne
/// doit plus être absorbé dans l'empan du nom : le sigle sort du masque, le nom
/// de la personne reste masqué. Le rapport de risque, calculé sur le texte
/// masqué, voit alors la fonction ; le texte envoyé au LLM garde le même nom
/// masqué et gagne seulement le sigle de fonction, jamais un nom.
///
/// Chemin mesuré : `Ecluse.redact` puis `restore` (ce que reçoit le LLM).
/// Données synthétiques (noms inventés).
void main() {
  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  group('le sigle sort de l\'empan du nom, le nom reste masqué', () {
    for (final (texte, sigle, nom) in [
      ("L'AMP Sophie Brunet a appelé la famille.", 'AMP', 'Brunet'),
      ("L'AES Nora Hérisson a appelé la famille.", 'AES', 'Hérisson'),
      ("Hier, l'AES Camille Fauvel a appelé la famille.", 'AES', 'Fauvel'),
      ('Hier, l’AES Camille Fauvel a appelé la famille.', 'AES', 'Fauvel'),
      ("Hier, l'AMP Léa Marchetti a appelé la famille.", 'AMP', 'Marchetti'),
      ('AES Camille Fauvel a appelé la famille.', 'AES', 'Fauvel'),
    ]) {
      test(texte, () async {
        final m = await masque(texte);
        expect(m, contains(sigle), reason: m);
        expect(m, isNot(contains(nom)), reason: m);
        final prenom = texte.split(' ').firstWhere(
            (w) => w == 'Sophie' || w == 'Nora' || w == 'Camille' || w == 'Léa',
            orElse: () => '');
        if (prenom.isNotEmpty) expect(m, isNot(contains(prenom)), reason: m);
        expect(m, contains('[NOM_'), reason: m);
      });
    }
  });

  // Reprise de la sonde de #873 : la règle ne vise que « L' » + AES / AMP.
  // Un patronyme à particule élidée en capitales dont la fin est un autre sigle
  // exclu (score, maladie, mot court) restait entièrement masqué sur `main` ; il
  // le reste (décision 94 : tout caractère masqué sur `main` le reste).
  group('invariant additif : aucun caractère masqué sur main ne sort', () {
    for (final texte in [
      "D'EVA Sophie a appelé.",
      'D’EVA Sophie a appelé.',
      "D'EVA SOPHIE a appelé.",
      'Patient : D\'EVA Sophie, né le 03/04/1950',
      "D'EVA Sophie\nTél 06 12 34 56 78",
      "Paul Morel et D'EVA Sophie",
      "L'EVA Marc",
      "D'IRA Marc est arrivé.",
      "D'APA Lucie est sortie.",
      "L'APA Julien est sorti.",
      "D'ALD Paul est sorti.",
      "D'EN Marc est arrivé.",
      "D'HTA Lucie",
      "L'AS Julie est sortie.",
      "D'ASH Hélène est sortie.",
      "D'IDE Marc est arrivé.",
      "D'AES Lucie est sortie.",
      "D'AMP Sophie Brunet est venue.",
      "L'IDE Sophie Brunet a appelé la famille.",
    ]) {
      test(texte, () async {
        final r = await Ecluse.redact(texte);
        // Le premier mot en capitales (patronyme à particule) et le prénom
        // ne doivent laisser aucun caractère en clair.
        final m = r.maskedText;
        for (final mot in RegExp(r'[A-ZÉ][A-Za-zÉé]+')
            .allMatches(texte)
            .map((x) => x.group(0)!)
            .where((w) => !{'Patient', 'Tél', 'Paul', 'Morel'}.contains(w))) {
          expect(m, isNot(contains(mot)), reason: '$mot dans $m');
        }
        expect(Ecluse.restore(m, r.mapping), texte);
      });
    }
  });

  group('un patronyme à particule élidée reste un nom', () {
    for (final (texte, nom) in [
      ("L'Hermite Sophie a appelé.", 'Hermite'),
      ("Sophie D'Angelo a appelé.", 'Angelo'),
      ("Mme Sophie L'Hostis a appelé.", 'Hostis'),
    ]) {
      test(texte, () async {
        final m = await masque(texte);
        expect(m, isNot(contains(nom)), reason: m);
      });
    }
  });

  group('noms voisins : le nom de personne voisin reste masqué', () {
    for (final texte in [
      "L'AMP Sophie Brunet et Mme Claire Martin ont appelé.",
      "Paul Morel, l'AES Nora Hérisson, 70000 Vesoul",
      "L'AMP Léa Marchetti, Dr Paul Durand",
      "Mme Rose Lambert, L'AES Gabin Jolivet",
      "L'IDE Sophie Brunet puis Louis Perrin",
    ]) {
      test(texte, () async {
        final m = await masque(texte);
        for (final mot in [
          'Brunet', 'Martin', 'Morel', 'Hérisson', 'Marchetti', 'Durand', //
          'Lambert', 'Jolivet', 'Perrin',
        ]) {
          expect(m, isNot(contains(mot)), reason: '$mot dans $m');
        }
      });
    }
  });
}
