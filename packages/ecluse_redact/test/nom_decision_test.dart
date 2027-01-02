import 'dart:math';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

/// P2-1857 : « Zelgof propose », « Responsable : Zelgof » sans civilité ni
/// prénom (mesure P2-1848). Noms inventés.
final Map<String, String Function(String)> _verbes = {
  'propose': (n) => '$n propose de décaler la réunion.',
  'valide': (n) => '$n valide le devis.',
  'demande': (n) => '- $n demande un point vendredi.',
  'est d’accord': (n) => 'Point clos.\n$n est d’accord.',
};

/// Les tournures qui suffisent à elles seules.
final Map<String, String Function(String)> _seules = {
  's’en charge': (n) => '$n s’en charge.',
  'responsable': (n) => 'Responsable : $n',
  'à faire': (n) => 'À faire ($n) : inventaire.',
  'avant le': (n) => 'Rédiger le compte rendu ($n, avant le 12/03).',
  'pour': (n) => 'Pour $n : commander les gants.',
};

/// 200 noms inventés, graine fixe.
List<String> _inventes() {
  const d = ['Br', 'K', 'Z', 'V', 'T', 'M', 'Qu', 'Pl', 'Gr', 'D'];
  const v = ['a', 'e', 'i', 'o', 'u', 'ou', 'an', 'el'];
  const f = ['nec', 'lin', 'gof', 'zec', 'rel', 'vaz', 'din', 'mont', 'ac'];
  final a = Random(1857);
  final noms = <String>{};
  while (noms.length < 200) {
    noms.add(d[a.nextInt(d.length)] +
        v[a.nextInt(v.length)] +
        (a.nextBool() ? 'r' : 'l') +
        v[a.nextInt(v.length)] +
        f[a.nextInt(f.length)]);
  }
  return noms.toList();
}

/// Devant un verbe, le nom revient une seconde fois.
final Map<String, String Function(String)> _tournures = {
  for (final e in _verbes.entries)
    e.key: (n) => '${e.value(n)} On reverra $n lundi.',
  ..._seules,
};

void main() {
  final noms = _inventes();
  for (final MapEntry(key: nom, value: phrase) in _verbes.entries) {
    test('« $nom » une seule fois : laissé en clair (limite écrite)', () async {
      for (final n in noms.take(20)) {
        expect((await Ecluse.redact(phrase(n))).maskedText, phrase(n));
      }
    });
  }

  // Mots de la sonde de #2544, qu'aucune liste du code ne porte.
  test('mots hors de toute liste, devant un verbe : lisibles', () async {
    const mots = 'Vaguemestre Apprenti Aumônier Nutritionniste Ostéopathe '
        'Orthoptiste Neuropsy Gériatres Terminé Intérim Libre Indéfini '
        'Collégial Partagé Weekend Tournante Épiphanie Chandeleur Ramadan '
        'Avent Carême Téléthon';
    for (final mot in mots.split(' ')) {
      for (final phrase in _verbes.values) {
        expect((await Ecluse.redact(phrase(mot))).maskedText, phrase(mot));
      }
    }
  });

  test('un nom connu du dossier est masqué devant un verbe', () async {
    final d = Dossier();
    await Ecluse.redact('Madame Zelgof est venue.', dossier: d);
    final r = await Ecluse.redact('Zelgof propose un essai.', dossier: d);
    expect(r.maskedText, isNot(contains('Zelgof')));
  });

  for (final MapEntry(key: nom, value: phrase) in _tournures.entries) {
    test('« $nom » : 0 nom en clair sur 200, texte restauré', () async {
      var enClair = 0;
      for (final n in noms) {
        final d = Dossier();
        final texte = phrase(n);
        final r = await Ecluse.redact(texte, dossier: d);
        if (r.maskedText.contains(n)) enClair++;
        expect(d.restore(r.maskedText), texte);
        d.fermer();
      }
      expect(enClair, 0);
    });
  }

  test('les autres mentions du même texte suivent', () async {
    final r = await Ecluse.redact(
        'Zelgof propose un essai. On reverra Zelgof lundi.');
    expect(r.maskedText, isNot(contains('Zelgof')));
  });

  for (final texte in const [
    'Direction propose un budget.',
    'Cuisine propose un nouveau menu.',
    'Équipe valide le roulement.',
    'Famille demande un rendez-vous.',
    'Lingerie signale un retard.',
    'Pharmacie valide la commande.',
    'Accueil confirme l’horaire.',
    'Kiné propose des créneaux.',
    'Comptabilité est d’accord.',
    'Économat prépare l’inventaire.',
    'Mairie confirme la subvention.',
    'Responsable : Cuisine',
    'À faire (Équipe) : inventaire.',
    'Rédiger le compte rendu (Lundi, avant le 12/03).',
    'Pour Information : la porte est réparée.',
    'Chacun s’en charge.',
    'Nous proposons de valider. Elle demande un délai.',
    'EXPÉDITEUR : le service\nObjet : devis',
  ]) {
    test('lisible : « $texte »', () async {
      expect((await Ecluse.redact(texte)).maskedText, texte);
    });
  }

  // Arbitrage du pilote sur #2544 : au plus 10 % par famille de témoins.
  const familles = <String, String>{
    'communes': 'Dole Besançon Vesoul Belfort Pontarlier Morteau Gray Lure '
        'Héricourt Audincourt Montbéliard Arbois Poligny Champagnole Luxeuil '
        'Ornans Baume-les-Dames Saint-Claude Lons-le-Saunier Maîche',
    'services et fonctions': 'Néphrologie Pneumologie Addictologie Imagerie '
        'Stérilisation Gériatre Cardiologue Psychiatre Kinésithérapie '
        'Oncologie Radiologie Tutrice Curatrice Hygiéniste Biomédical '
        'Réanimation Orthophonie Ergothérapie Diététique Pédopsychiatrie',
    'valeurs sans personne': 'Néant Vacant Inconnu Inconnue Idem Aucun Aucune '
        'Avis Résumer Information Rappel Mémoire Suite',
    'jours et fêtes': 'Carnaval Halloween Toussaint Ascension Pentecôte '
        'Armistice Noël Pâques Mardi Août',
  };
  for (final MapEntry(key: famille, value: mots) in familles.entries) {
    test('$famille : au plus 10 % masqués', () async {
      final masques = <String>[];
      var total = 0;
      for (final mot in mots.split(' ')) {
        for (final MapEntry(key: tournure, value: phrase)
            in _tournures.entries) {
          // Derrière « Responsable : » et « À faire ( », une commune reste
          // masquée : ils annoncent une personne.
          if (famille == 'communes' &&
              (tournure == 'responsable' || tournure == 'à faire')) {
            continue;
          }
          total++;
          final texte = phrase(mot);
          if ((await Ecluse.redact(texte)).maskedText != texte) {
            masques.add(texte);
          }
        }
      }
      expect(masques.length / total, lessThanOrEqualTo(0.10),
          reason: '$masques');
    });
  }

  test('un patronyme homonyme d’une commune, derrière « Responsable : »',
      () async {
    for (final nom in ['Roux', 'Blanc', 'Bernard', 'Fontaine']) {
      expect((await Ecluse.redact('Responsable : $nom')).maskedText,
          isNot(contains(nom)));
    }
  });

  test('le dossier n’apprend pas le mot', () async {
    final d = Dossier();
    await Ecluse.redact('Zelgof s’en charge.', dossier: d);
    final r = await Ecluse.redact('Le mot Zelgof est noté.', dossier: d);
    expect(r.maskedText, contains('Zelgof'));
  });
}
