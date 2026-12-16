import 'package:ecluse_redact/ecluse_redact.dart';
// ignore: avoid_relative_lib_imports
import 'package:ecluse_redact/src/heuristics/noms_communs_sujet.dart';
import 'package:test/test.dart';

/// Nom de famille seul devant un verbe, formes restées en clair après P2-613
/// (P2-619, décision 134) : les 48 « fuites anciennes » de la sonde de #1016.
///
/// Chemin mesuré : `Ecluse.redact(texte)` sans option (ce que reçoit le LLM).
/// Noms inventés (aucune donnée réelle). Le verbe n'est jamais masqué.
void main() {
  const colis = 'Un colis est arrivé.';
  // Texte -> mots qui ne doivent plus apparaître dans le texte masqué.
  final masques = <String, List<String>>{
    // « a » + participe irrégulier ou accordé.
    for (final p in [
      'dû partir', 'lu le courrier', 'bu un café', 'cru bien faire',
      'vécu seul', 'couru', 'ri', 'dormi', 'vomi', 'tenu bon',
      'craint le pire', 'obtenu un accord', 'demandée', //
    ])
      '$colis Garmondin a $p.': ['Garmondin'],
    // Autres auxiliaires.
    '$colis Garmondin est venu hier.': ['Garmondin'],
    '$colis Garmondin est tombé hier.': ['Garmondin'],
    '$colis Garmondin avait demandé un rendez-vous.': ['Garmondin'],
    '$colis Garmondin aurait refusé.': ['Garmondin'],
    '$colis Garmondin va demander un rendez-vous.': ['Garmondin'],
    "$colis Garmondin s'est plaint.": ['Garmondin'],
    '$colis Garmondin et Pruvostel ont refusé.': ['Garmondin', 'Pruvostel'],
    // Négation.
    "$colis Garmondin n'a pas demandé de rendez-vous.": ['Garmondin'],
    '$colis Garmondin n’a rien dit.': ['Garmondin'],
    '$colis Garmondin a pas répondu.': ['Garmondin'],
    // Adverbe ou pronom intercalé.
    '$colis Garmondin a bien reçu le courrier.': ['Garmondin'],
    '$colis Garmondin a déjà refusé.': ['Garmondin'],
    '$colis Garmondin a encore demandé.': ['Garmondin'],
    '$colis Garmondin, lui, a refusé.': ['Garmondin'],
    '$colis Garmondin lui a demandé.': ['Garmondin'],
    '$colis Garmondin nous a appelé.': ['Garmondin'],
    // Saut de ligne.
    '$colis Garmondin\na demandé un rendez-vous.': ['Garmondin'],
    '$colis Garmondin a\ndemandé un rendez-vous.': ['Garmondin'],
    // Casse.
    '$colis Garmondin A demandé un rendez-vous.': ['Garmondin'],
    '$colis Garmondin a DEMANDÉ un rendez-vous.': ['Garmondin'],
    // Lettres hors Latin-1.
    '$colis Łukoszewin a demandé un rendez-vous.': ['Łukoszewin'],
    '$colis Şahinoğlu a demandé un rendez-vous.': ['Şahinoğlu'],
    // Ancien témoin de nom_sur_deux_lignes_test : « Dupont est venue » est lu.
    'Mme Marie\nDupont est venue.': ['Dupont'],
    // Tiret entre deux noms.
    '$colis Garmondin – Pruvostel a refusé le transfert.': [
      'Garmondin',
      'Pruvostel',
    ],
    // Ponctuation et mots voisins.
    "parce qu'Garmondin a refusé.": ['Garmondin'],
    '(Garmondin) a refusé.': ['Garmondin'],
    '"Garmondin" a refusé.': ['Garmondin'],
    'Garmondin. a refusé.': ['Garmondin'],
    'Infirmière Garmondin a refusé le soin.': ['Garmondin'],
    'Chez Garmondin a été constaté un hématome.': ['Garmondin'],
  };
  for (final MapEntry(key: texte, value: mots) in masques.entries) {
    test('masqué : ${texte.replaceAll('\n', '⏎')}', () async {
      final r = await Ecluse.redact(texte);
      for (final mot in mots) {
        expect(r.maskedText, isNot(contains(mot)), reason: r.maskedText);
      }
      expect(Ecluse.restore(r.maskedText, r.mapping), texte);
    });
  }

  // Le verbe et les mots autour ne sont jamais masqués avec le nom.
  test('le verbe reste lisible', () async {
    final r = await Ecluse.redact('$colis Garmondin n’a pas demandé hier.');
    expect(r.maskedText, contains('n’a pas demandé hier'),
        reason: r.maskedText);
  });

  // Formes que la règle ne lit pas encore : listées une à une dans LIMITES.md
  // (ligne PN6). Elles restent en clair ; si l'une est un jour masquée, ce
  // test doit changer avec la ligne de LIMITES.md.
  const limites = <String, String>{
    // Présent : aucun verbe n'est reconnu sans lexique (désactivé par défaut).
    '$colis Garmondin demande un rendez-vous.': 'Garmondin',
    // É décomposé (e + U+0301) : les détecteurs lisent un texte sans diacritique
    // combinant, « demande\u0301 » y devient « demande », indiscernable du présent.
    '$colis Garmondin a demande\u0301 un rendez-vous.': 'Garmondin',
    // Deux noms : le second est après « à », une tournure que la règle ne lit
    // pas ; le premier, devant « a demandé », est masqué.
    '$colis Garmondin a demandé à Pruvostel un rendez-vous.': 'Pruvostel',
    // Nom suivi d'un nom entre virgules : le sujet réel est « La sœur ».
    'La sœur de Garmondin, Pruvostel, a appelé.': 'Garmondin',
    // Passif avec « être » : non lu (faux positifs : « Le Tri est fermé »).
    '$colis Garmondin est hospitalisé.': 'Garmondin',
    '$colis Garmondin est transmis.': 'Garmondin',
    // Nom en minuscules : « qui a demandé », « il a demandé » sont partout.
    '$colis garmondin a demandé un rendez-vous.': 'garmondin',
    'La fille de garmondin a été prévenue.': 'garmondin',
  };
  for (final MapEntry(key: texte, value: reste) in limites.entries) {
    test('limite connue, en clair : $texte', () async {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, contains(reste), reason: r.maskedText);
    });
  }

  // Un verbe au pluriel exige deux noms ; « FABRE et Associés » est une raison
  // sociale.
  const clairs = <String, String>{
    '$colis Associés ont écrit.': 'Associés',
    'Nadia FABRE est venue. FABRE et Associés ont écrit.': 'Associés',
  };
  for (final MapEntry(key: texte, value: reste) in clairs.entries) {
    test('en clair : $texte', () async {
      final r = await Ecluse.redact(texte);
      expect(r.maskedText, contains(reste), reason: r.maskedText);
    });
  }

  // Principe 0 / budget de faux positifs : les mots de la liste fermée de
  // P2-618 (noms communs, sigles, étiquettes) ne deviennent pas des noms
  // devant les nouvelles formes, comme devant « a » + participe.
  const mots = [
    'Adresse', 'Téléphone', 'Motif', 'Objet', 'Statut', 'Pharmacie',
    'Préfecture', 'Institut', 'Maternité', 'CNIL', 'SAMU', 'Caf', 'Cpam',
    'Traitement', 'Examen', 'Transfert', 'Repas', 'Accord', 'Sortie', //
    'Visite', 'Réunion', 'Plainte', 'Contrat',
  ];
  const modeles = [
    '%s est arrivé.',
    '%s avait demandé un rendez-vous.',
    "%s n'a pas répondu.",
    '%s a bien validé le dossier.',
    '%s va demander un rendez-vous.',
    '%s a lu le dossier.',
  ];
  test('mots de la liste P2-618 : en clair devant les nouvelles formes',
      () async {
    final surplus = <String>[];
    for (final mot in mots) {
      for (final modele in modeles) {
        final texte = modele.replaceFirst('%s', mot);
        for (final t in [texte, '$colis $texte']) {
          final r = await Ecluse.redact(t);
          if (r.maskedText != t) surplus.add(t);
        }
      }
    }
    expect(surplus, isEmpty);
  });

  test('les mots témoins sont bien dans la liste fermée de P2-618', () {
    String plie(String s) => s.toLowerCase().replaceAll('é', 'e');
    for (final mot in mots) {
      expect(nomsCommunsSujet.contains(plie(mot)), isTrue, reason: mot);
    }
  });
}
