import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1469 (reprise de P2-1385) : sous « Salarié | Julie Zanbraec », la première colonne d'un tableau
/// « libellé | valeur » n'est pas une colonne de noms. Noms synthétiques.
void main() {
  Future<String> redige(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    return r.maskedText;
  }

  test('les libellés restent lisibles, le nom reste masqué', () async {
    for (final tete in [
      'Salarié',
      'Salariée',
      'Bénéficiaire',
      'Patient',
      'Résident',
      'Nom',
    ]) {
      for (final sep in ['\t', ';']) {
        final texte = [
          '$tete${sep}Julie ZANBRAEC',
          'Matricule${sep}48213',
          'Poste${sep}Aide-soignante',
          'Service${sep}Hébergement',
          'Téléphone${sep}06 39 98 12 34',
          'N° de sécurité sociale${sep}non communiqué',
          'Ancienneté${sep}6 ans',
          'Statut${sep}CDI',
        ].join('\n');
        final sortie = await redige(texte);
        for (final libelle in [
          'Matricule',
          'Poste',
          'Service',
          'Téléphone',
          'N° de sécurité sociale',
          'Ancienneté',
          'Statut',
        ]) {
          expect(sortie, contains('\n$libelle$sep'), reason: texte);
        }
        expect(sortie, isNot(contains('ZANBRAEC')), reason: texte);
      }
    }
  });

  test('un tableau de personnes ne change pas', () async {
    for (final entete in ['Salarié\tPoste', 'Nom\tFonction', 'Nom\tVille']) {
      final sortie =
          await redige('$entete\nPoste\tIDE\nGrade\tIDE\nZanbraec\tIDE');
      expect(sortie, isNot(matches(r'\n(Poste|Grade|Zanbraec)\t')),
          reason: entete);
    }
  });

  // « Poste » est un patronyme : seul, ou à côté d'un nom, il reste masqué.
  test('un seul libellé, ou un autre mot dans la colonne : rien ne change',
      () async {
    for (final texte in [
      'Salarié\tZANBRAEC\nPoste\tIDE\nPoste\tAS',
      'Salarié\tZANBRAEC\nPoste\tIDE\nGrade\t2\nQuorvaux\tAS',
    ]) {
      expect(await redige(texte), isNot(contains('\nPoste\t')), reason: texte);
    }
  });

  String f(String entete, [String suite = '']) => '$entete\nMatricule\t48213\n'
      'Poste\tAide-soignante\nService\tHébergement$suite';

  test('une personne nommée comme un libellé reste masquée partout', () async {
    for (final texte in [
      f('Salarié\tJulie POSTE'),
      f('Salarié\tSoanig POSTE'),
      'Salarié;Ylwen POSTE\nPoste;IDE\nService;Nuit',
      'Nom\tSoanig SALAIRE\nSalaire\t1 850 €\nAncienneté\t6 ans',
      f('Salarié\tJulie POSTE', '\n\nSignature : Poste'),
      f('Salarié\tJulie POSTE', '\n\nFait à Dole, lu et approuvé, POSTE'),
      f('Salarié\tJulie ZANBRAEC', '\nRéférent\tSoanig Poste'),
      f('Salarié\tJulie ZANBRAEC', '\nTuteur\tJulie Poste'),
    ]) {
      final sortie = await redige(texte);
      expect(
          sortie.toLowerCase(), isNot(matches(r'(julie|soanig|ylwen) poste')),
          reason: texte);
      expect(sortie, isNot(matches(r'(soanig SALAIRE|[:,] (Poste|POSTE)$)')),
          reason: texte);
    }
    final dossier = Dossier();
    await Ecluse.redact(f('Salarié\tJulie POSTE'), dossier: dossier);
    final suite = await Ecluse.redact('Signature : Poste', dossier: dossier);
    expect(suite.maskedText, isNot(contains('Poste')));
    dossier.fermer();
  });

  test('sans personne à droite de l’en-tête, rien ne change', () async {
    for (final texte in [
      'Nom\tLundi\nPoste\tx\nGrade\ty',
      'Patient;Dole\nPoste;x\nGrade;y',
      'Salarié\t25000\nPoste\tx\nSalaire\ty',
    ]) {
      final sortie = await redige(texte);
      expect(sortie, isNot(contains('\nPoste')), reason: texte);
    }
  });

  // Accord du mainteneur : la colonne des libellés seulement. La pièce
  // suivante du dossier reste masquée comme avant.
  test('le dossier apprend le libellé comme avant', () async {
    for (final suite in [
      'Signature : Poste',
      'Poste sera là lundi.',
      'Poste',
      'Transmis à POSTE ce matin.',
    ]) {
      final dossier = Dossier();
      final r =
          await Ecluse.redact(f('Salarié\tJulie ZANBRAEC'), dossier: dossier);
      expect(r.maskedText, contains('\nPoste\t'));
      final apres = await Ecluse.redact(suite, dossier: dossier);
      expect(apres.maskedText.toLowerCase(), isNot(contains('poste')),
          reason: suite);
      dossier.fermer();
    }
  });

  // La cellule est comparée telle qu'elle est écrite : normalisée, elle perdait
  // les lettres hors du français et le nom repartait en clair.
  test('une cellule « libellé + nom » reste masquée', () async {
    for (final cellule in [
      'Poste 王伟',
      'Service Đỗ',
      'Service Анна Петрова',
      'Poste Ñó',
      'P. Oste',
      'S. Alaire',
      'Poste (王伟)',
      '王伟 Poste',
    ]) {
      final sortie = await redige('Salarié\tJulie ZANBRAEC\n$cellule\tIDE\n'
          'Matricule\t48213\nStatut\tCDI\nEmploi\tAS');
      expect(sortie, isNot(contains(cellule)), reason: cellule);
    }
  });

  // Que des libellés qui sont aussi des patronymes : peut-être des personnes.
  test('sans libellé sûr, rien ne change', () async {
    for (final texte in [
      'Nom\tJulie Martin\nPoste\tIDE\nSalaire\tAS\nGrade\tASH',
      'Salarié;Julie Martin\nPoste;06 39 98 12 34\nGrade;06 39 98 56 78',
    ]) {
      final sortie = await redige(texte);
      for (final mot in ['Poste', 'Salaire', 'Grade']) {
        expect(sortie, isNot(contains(mot)), reason: texte);
      }
    }
  });

  test('l’aperçu propose ce que redact masque, et le dossier apprend autant',
      () async {
    final texte = f('Salarié\tJulie ZANBRAEC');
    final dossier = Dossier();
    final p = await Apercu.propose(texte, dossier: dossier);
    expect(p.entites.map((e) => e.valeur), isNot(contains('Poste')));
    final r = await Apercu.applique(p, const DecisionApercu(),
        texteAEnvoyer: texte, dossier: dossier);
    expect(r.maskedText, (await Ecluse.redact(texte)).maskedText);
    final suite = await Ecluse.redact('Signature : Poste', dossier: dossier);
    expect(suite.maskedText, isNot(contains('Poste')));
    dossier.fermer();
  });

  test('un nom fourni par l’application reste masqué', () async {
    final dossier = Dossier(patronymesConnus: PatronymesConnus(['Poste']));
    final r =
        await Ecluse.redact(f('Salarié\tJulie ZANBRAEC'), dossier: dossier);
    expect(r.maskedText, isNot(contains('Poste')));
    dossier.fermer();
  });

  test('un prénom à droite : « Poste », « Grade », « Salaire » restent masqués',
      () async {
    for (final texte in [
      'Nom;Julie Martin\nPoste;Hugo\nSalaire;Paul\nService;Nuit',
      'Nom;Julie Martin\nSalaire;Hugo\nEmploi;Paul',
      'Nom;Julie Martin\nPoste;Hugo\nService;Nadia',
      'Nom;Julie Martin\nPoste;Hugo\nStatut;Nadia',
      'Nom\tJulie Martin\nPoste\tHugo\nService\tPaul',
      'Nom\tAnne Marie\nPoste\tHugo\nGrade\tNadia\nService\tPaul',
      'Nom\tJulie Martin\nPoste\tHugo Brelouvec\nService\tNuit',
    ]) {
      final sortie = await redige(texte);
      expect(sortie, isNot(matches(r'\n(Poste|Grade|Salaire)[;\t]')),
          reason: texte);
    }
  });

  test('200 fiches ordinaires : « Poste », « Grade », « Salaire » lisibles',
      () async {
    const noms = ['Zanbraec', 'Quorvaux', 'Tavimbert', 'Brelouvec', 'Malvaux'];
    const prenoms = ['Julie', 'Hugo', 'Nadia', 'Paul', 'Claire'];
    const postes = ['Infirmière', 'Aide-soignant', 'Secrétaire', 'Ouvrier'];
    var masques = 0;
    for (var i = 0; i < 200; i++) {
      final texte = 'Salarié\t${prenoms[i % 5]} ${noms[(i ~/ 5) % 5]}\n'
          'Poste\t${postes[i % 4]}\n'
          'Grade\t${1 + i % 9}\n'
          'Salaire\t1 ${100 + i} €\n'
          'Service\tNuit';
      final sortie = await redige(texte);
      for (final l in ['Poste', 'Grade', 'Salaire']) {
        if (!sortie.contains('\n$l\t')) masques++;
      }
    }
    expect(masques, 0);
  });
}
