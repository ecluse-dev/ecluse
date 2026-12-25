import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1123 : « APPEL DE LA VEUVE X CE MATIN » en capitales laissait X en
/// clair. Tous les noms sont inventés.
void main() {
  Future<String> masque(String texte, {Dossier? dossier}) async {
    final r = await Ecluse.redact(texte, dossier: dossier);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  const debuts = [
    'ZAVR', 'QUORV', 'BREL', 'DROUV', 'KERM', 'VASTR', 'PLOUV', 'GRIM' //
  ];
  const fins = ['ILLEC', 'AUX', 'ANDON', 'IGNOT', 'ELOUP'];
  final noms = [
    for (final d in debuts)
      for (final f in fins) '$d$f',
  ];

  test('200 « APPEL DE LA VEUVE X CE MATIN » : aucun nom en clair', () async {
    const formes = [
      'APPEL DE LA VEUVE {} CE MATIN',
      'LA VEUVE {} RAPPELLE.',
      'VISITE CHEZ LA VEUVE {} DEMAIN',
      'COURRIER À LA VEUVE {} REÇU',
      'LA VEUVE {} TOUJOURS ABSENTE',
    ];
    final fuites = <String>[];
    for (var i = 0; i < 200; i++) {
      final nom = noms[i % noms.length];
      final texte =
          formes[(i ~/ noms.length) % formes.length].replaceFirst('{}', nom);
      if ((await masque(texte)).contains(nom)) fuites.add(texte);
    }
    expect(fuites, isEmpty);
  });

  test('particule, élision, nom composé et prénom derrière', () async {
    for (final nom in [
      'LE ZAVRILLEC',
      'VAN DER QUORVAUX',
      "D'ANDRELOUP",
      'BRELARD-QUORVAUX',
      'ZAVRILLEC ROBERTE',
    ]) {
      final sortie = await masque('APPEL DE LA VEUVE $nom CE MATIN');
      for (final mot in nom.split(RegExp("[ '-]"))) {
        if (mot.length > 3) expect(sortie, isNot(contains(mot)), reason: nom);
      }
    }
  });

  test('le nom est repris dans la pièce suivante, la négation reste', () async {
    final dossier = Dossier();
    await masque('APPEL DE LA VEUVE ZAVRILLEC CE MATIN', dossier: dossier);
    final suite = await masque('ZAVRILLEC PASSE. Il ne faut pas la lever.',
        dossier: dossier);
    expect(suite, isNot(contains('ZAVRILLEC')));
    expect(suite, contains('Il ne faut pas la lever.'));
  });

  test('témoins : « LA VEUVE » sans nom, 5 % au plus', () async {
    const suites = [
      'CE MATIN', 'DU MAIRE', 'DE GUERRE', 'JOYEUSE', 'ÉPLORÉE', //
      'EST PARTIE', 'HABITE SEULE', 'NE DORT PAS', 'A APPELÉ', 'ET SON FILS',
      'DU VOISIN', 'DÉPRIMÉE', 'TRÈS AGITÉE', 'SOUHAITE RENTRER',
      'REFUSE LA TOILETTE', 'DEPUIS MARS', 'AU SECOND ÉTAGE', 'CONFUSE',
      'PRÉSENTE CE JOUR', 'RAPPELLERA DEMAIN', 'MANGE PEU', 'VIT À DOMICILE',
      'PENSIONNÉE', 'DÉSEMPARÉE', 'BÉNÉFICIE DE L’APA', 'SOUFFRE BEAUCOUP',
      'AIMERAIT SORTIR', 'CHAMBRE 12', 'NONAGÉNAIRE', 'BIEN ENTOURÉE',
      'PLEURE SOUVENT', 'PERD LA MÉMOIRE', 'ACCEPTE L’AIDE', 'SEULE',
      'QUI VIENT',
      'SOUS TUTELLE', 'EN DEUIL', 'RECLUSE', 'COQUETTE', 'DU DEUXIÈME',
    ];
    final masques = <String>[];
    for (final s in suites) {
      final texte = 'APPEL DE LA VEUVE $s.';
      if (await masque(texte) != texte) masques.add(texte);
    }
    print('témoins masqués : ${masques.length} / ${suites.length} $masques');
    expect(masques.length, lessThanOrEqualTo(suites.length ~/ 20));
  });
}
