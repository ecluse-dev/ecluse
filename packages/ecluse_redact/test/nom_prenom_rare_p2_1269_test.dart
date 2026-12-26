import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1269 : « Libellé : NOM Prénom » quand le prénom est absent des listes.
void main() {
  Future<String> envoye(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  test('200 lignes « Libellé : NOM Prénom » : aucune en clair', () async {
    const libelles = ['Déclarant', 'Déclarante', 'Stagiaire'];
    const debuts = ['QUER', 'NER', 'TAN', 'VAU', 'FAU', 'LOR', 'PEL', 'KERV'];
    const fins = ['VAUX', 'GUILLO', 'TIGNAN', 'RELEC', 'QUEMBERG'];
    const prenoms = ['Priyan', 'Thị-Lan', 'Soanig', 'Jyoti', 'Eliwan'];
    var total = 0;
    final enClair = <int>[];
    for (var i = 0; i < 200; i++) {
      final nom = '${debuts[i % debuts.length]}${fins[(i ~/ 8) % fins.length]}';
      final prenom = prenoms[(i ~/ 40) % prenoms.length];
      final texte = '${libelles[i % libelles.length]} : $nom $prenom';
      final sortie = await envoye(texte);
      total++;
      if (sortie.contains(nom) || sortie.contains(prenom)) enClair.add(i);
    }
    expect(total, 200);
    expect(enClair, isEmpty);
  });

  test('un intitulé de stage derrière le libellé reste lisible', () async {
    for (final texte in const [
      'Stagiaire : BEP Cuisine',
      'Stagiaire : CAPA Horticulture',
      'Stagiaire : SEGPA Habitat',
      'Stagiaire : PEUGEOT Sochaux',
    ]) {
      expect(await envoye(texte), texte);
    }
  });

  test('sans libellé, la forme n’est pas lue', () async {
    const texte = 'Atelier : NERVAUX Priyan';
    expect(await envoye(texte), texte);
  });
}
