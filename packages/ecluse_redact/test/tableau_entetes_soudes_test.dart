import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// En-têtes « nom » ou « prénom » soudés à un mot de personne (P2-1045).
///
/// « Nom_Abonné », « nom_client », « PrénomUsager » : l'en-tête n'était reconnu
/// que s'il figurait mot pour mot dans la liste, et le patronyme partait en
/// clair. Les noms de ce fichier sont inventés.
void main() {
  const personnes = [
    'abonné', 'abonnée', 'client', 'cliente', 'salarié', 'salariée', //
    'patient', 'patiente', 'résident', 'résidente', 'usager', 'usagère',
    'titulaire', 'contact',
  ];
  const debuts = [
    'Quor', 'Zel', 'Bramm', 'Vau', 'Tasqu', 'Mirv', 'Olgr', 'Penv', 'Dru', //
    'Harz',
  ];
  const fins = ['vaux', 'ande', 'iquet', 'oreau', 'uzzi'];
  final noms = [
    for (final d in debuts)
      for (final f in fins) '$d$f',
  ];

  String majuscule(String m) => m[0].toUpperCase() + m.substring(1);
  List<String> soudures(String a, String b) => [
        '${majuscule(a)}_${majuscule(b)}',
        '${majuscule(a)} $b',
        '${majuscule(a)}-${majuscule(b)}',
        '$a${majuscule(b)}',
      ];

  Future<String> masque(String texte) async {
    final r = await Ecluse.redact(texte);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte,
        reason: 'restauration inexacte');
    return r.maskedText;
  }

  String tableau(String entete) => [
        'ID;$entete;Ville',
        for (var i = 0; i < noms.length; i++) '${1000 + i};${noms[i]};Lieu',
      ].join('\n');

  for (final mot in ['nom', 'prénom']) {
    for (final personne in personnes) {
      test('« $mot » et « $personne », deux ordres, quatre soudures', () async {
        for (final entete in [
          ...soudures(mot, personne),
          ...soudures(personne, mot),
        ]) {
          final sortie = await masque(tableau(entete));
          final clairs = [
            for (final n in noms)
              if (sortie.contains(n)) n,
          ];
          expect(clairs, isEmpty, reason: entete);
        }
      });
    }
  }

  test('le fichier constaté : les trois colonnes', () async {
    final sortie = await masque('"ID_Abonné","Nom_Abonné","Prénom_Abonné"\n'
        '"12","Quorvaux","Tymea"\n\nVu Quorvaux lundi.');
    expect(sortie, isNot(contains('Quorvaux')));
    expect(sortie, isNot(contains('Tymea')));
  });

  test('en-tête à espaces et soulignés, en minuscules', () async {
    final sortie = await masque('nom_client, prenom_client, ville\n'
        'Quorvaux, Tymea, Lieu');
    expect(sortie, isNot(contains('Quorvaux')), reason: sortie);
  });

  test('la colonne « Prénom » n\'établit pas de patronyme', () async {
    final sortie =
        await masque('Prénom_Client;Ville\nZzorglub;Lieu\n\nVu Zzorglub.');
    expect(sortie, contains('Vu Zzorglub'), reason: sortie);
  });

  test('les en-têtes de choses restent lisibles', () async {
    for (final chose in ['produit', 'fichier', 'service']) {
      for (final entete in [
        ...soudures('nom', chose),
        ...soudures(chose, 'nom'),
      ]) {
        final sortie = await masque(tableau(entete));
        expect(noms.where((n) => !sortie.contains(n)), isEmpty, reason: entete);
      }
    }
  });

  test('une phrase à virgules n\'est pas un en-tête', () async {
    final sortie = await masque(
        'Nom client, merci de vérifier\nquorvaux à revoir, sans suite');
    expect(sortie.split('\n').last, 'quorvaux à revoir, sans suite');
  });

  group('décision 286 : à côté d\'une colonne de personnes', () {
    for (final (texte, nom) in const [
      ('Nom_Client\tConjoint\tAgent\nMalvaux\tDRUTANDE\tMalvaux', 'DRUTANDE'),
      (
        'Salarié\tContact nom\tSuppléant\nDrutande\tDrutande\tPenvoreau',
        'Penvoreau'
      ),
      ('Agent\tNom_Client\tRéférent\nMALVAUX\tMalvaux\tHarzuzzi', 'Harzuzzi'),
    ]) {
      test('$nom reste masqué', () async {
        expect(await masque(texte), isNot(contains(nom)));
      });
    }
  });
}
