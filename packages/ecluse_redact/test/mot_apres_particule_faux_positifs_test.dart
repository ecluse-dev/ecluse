import 'dart:convert';
import 'dart:io';

import 'package:ecluse_redact/ecluse_redact.dart';
import 'package:test/test.dart';

import 'support/cout.dart';

/// P2-467 (décision 88) : P2-456 masquait comme NOM le mot capitalisé collé
/// derrière un patronyme à particule en capitales, même quand ce mot est une
/// étiquette de formulaire, un mot d'usage, une commune, un type
/// d'établissement ou un sigle (73 faux positifs relevés par la sonde sur #814 ;
/// 8 à 25 % des témoins par famille au corpus de P2-468). Pire : l'étiquette
/// masquée emportait avec elle la lisibilité de sa donnée. Données synthétiques ;
/// chemin mesuré : `Ecluse.redact` puis `restore`.
void main() {
  Future<void> lisible(String texte, String mot) async {
    final r = await Ecluse.redact(texte);
    expect(r.maskedText, contains(mot), reason: r.maskedText);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
  }

  Future<void> masque(String texte, String mot) async {
    final r = await Ecluse.redact(texte);
    expect(r.maskedText, isNot(contains(mot)), reason: r.maskedText);
    expect(Ecluse.restore(r.maskedText, r.mapping), texte);
  }

  // Reprise 3/5 (arbitrage du pilote sur la sonde #826, 2e passage) : un mot
  // n'est JAMAIS retiré de l'empan d'un nom s'il est un patronyme ou un prénom
  // des fichiers INSEE du dépôt. 116 régressions : « Claire LE FORT Maison »
  // laissait « Maison » en clair alors que `main` le masquait.
  String plie(String s) => String.fromCharCodes(
        s.toLowerCase().runes.map((c) => switch (String.fromCharCode(c)) {
              'é' || 'è' || 'ê' || 'ë' => 0x65,
              'à' || 'â' => 0x61,
              'î' || 'ï' => 0x69,
              'ô' => 0x6f,
              'ù' || 'û' => 0x75,
              'ç' => 0x63,
              _ => c,
            }),
      );

  Set<String> motsInsee() {
    final mots = <String>{};
    for (final f in const [
      'patronymes_effectifs.tsv.gz',
      'first_names_effectifs.tsv.gz',
    ]) {
      // (fichiers à effectifs : le mot est la première colonne)
      final octets = File('../ecluse_reference/assets/$f').readAsBytesSync();
      for (final l in const LineSplitter().convert(
        utf8.decode(gzip.decode(octets)),
      )) {
        if (l.isEmpty || l.startsWith('#')) continue;
        mots.add(plie(l.split('\t').first));
      }
    }
    // Reprise 4/5 : le troisième fichier INSEE du dépôt, la liste des prénoms
    // (un prénom par ligne, sans effectif), n'était pas lu : « Nir », « Adeli »,
    // « Date » et « Samu » en sont, et passaient en clair derrière un nom.
    final liste =
        File('../ecluse_reference/assets/first_names.txt.gz').readAsBytesSync();
    for (final l
        in const LineSplitter().convert(utf8.decode(gzip.decode(liste)))) {
      if (l.isEmpty || l.startsWith('#')) continue;
      mots.add(plie(l.trim()));
    }
    return mots;
  }

  group('critère INSEE : aucun mot retiré n\'est patronyme ni prénom', () {
    test('listes de la règle contre les trois fichiers INSEE du dépôt', () {
      final insee = motsInsee();
      expect(insee, isNotEmpty);
      final fautifs = NameDetector.motsRetiresDeLEmpanPourTest
          .where(insee.contains)
          .toList()
        ..sort();
      expect(fautifs, isEmpty);
    });

    // Les 14 mots de la sonde, huit formes chacun : le patronyme reste masqué.
    for (final mot in const [
      'Maison', 'Saad', 'Compte', 'Police', 'Pasa', 'Lieu', 'Prenom',
      'Courrier', 'Pavillon', 'Signe', 'Bilan', 'Née', 'Tel', 'Mail', //
    ]) {
      for (final (forme, texte) in [
        ('phrase', 'Claire LE FORT $mot est venue.'),
        ('naissance', 'Claire LE FORT $mot, née le 03/04/1950'),
        ('adresse', 'Lucie DU BOIS $mot\n12 rue des Lilas, 70000 Vesoul'),
        ('insécable', 'Claire LE FORT $mot est venue.'),
        ('épouse', 'Anne VAN DER BERG $mot, épouse Martin'),
      ]) {
        test('$mot, $forme', () => masque(texte, mot));
      }
    }
  });

  group('commune suivie de son code postal : masquée (sonde #826)', () {
    for (final (texte, commune) in const [
      ('Claire LE FORT Vesoul 70000', 'Vesoul'),
      ('Claire LE FORT Saint-Claude 39200', 'Saint-Claude'),
      ('Claire LE FORT Lons-le-Saunier 39000', 'Lons-le-Saunier'),
      ('Claire LE FORT Pontarlier 25300', 'Pontarlier'),
      ('Paul DE LA ROCHE Gray 70100 est venu.', 'Gray'),
      ('Claire LE FORT Vesoul\u00A070000', 'Vesoul'),
      ('Anne VAN DER BERG Lure 70200, tél 06 12 34 56 78', 'Lure'),
    ]) {
      test(texte, () => masque(texte, commune));
    }
  });

  // Arbitrage du pilote sur #826 (principe 0, décision 49) : un mot homonyme
  // d'une commune derrière un nom à particule est un patronyme possible ; une
  // fuite de nom est pire qu'un sur-masquage, le mot reste masqué (comme sur
  // `main`). La forme de lieu explicite (« à Lure », « née à Lure », « domicilié
  // à Lure », « (Lure 70200) ») n'est jamais le mot collé au nom : cette règle
  // ne la touche pas. « Pontarlier est sa ville natale » n'en est pas une : un
  // lieu de naissance est un quasi-identifiant.
  group('homonyme d\'une commune derrière un nom à particule : masqué', () {
    for (final (texte, mot) in const [
      ('Julien LE GALL Roux est venue.', 'Roux'),
      ('Claire LE FORT Bonnet est venue.', 'Bonnet'),
      ('Paul DE LA ROCHE Fontaine est venue.', 'Fontaine'),
      ('Lucie DU BOIS Blanc est venue.', 'Blanc'),
      ('Marc DE FABRE Guérin est venue.', 'Guérin'),
      ('Sophie DES ROCHES Boyer est venue.', 'Boyer'),
      ('Anne VAN DER BERG Rivière est venue.', 'Rivière'),
      ('Julien LE GALL Brunet est venue.', 'Brunet'),
      ('Claire LE FORT Gaillard est venue.', 'Gaillard'),
      ('Paul DE LA ROCHE Fleury est venue.', 'Fleury'),
      ('Lucie DU BOIS Royer est venue.', 'Royer'),
      ('Marc DE FABRE Baron est venue.', 'Baron'),
      ('Sophie DES ROCHES Bailly est venue.', 'Bailly'),
      ('Anne VAN DER BERG Besson est venue.', 'Besson'),
      ('Julien LE GALL Rémy est venue.', 'Rémy'),
      ('Claire LE FORT Perrier est venue.', 'Perrier'),
      ('Paul DE LA ROCHE Barré est venue.', 'Barré'),
      ('Lucie DU BOIS Bouchet est venue.', 'Bouchet'),
      ('Marc DE FABRE Humbert est venue.', 'Humbert'),
      ('Sophie DES ROCHES Pasquier est venue.', 'Pasquier'),
      ('Anne VAN DER BERG Lure est venue.', 'Lure'),
      ('Claire LE FORT Pontarlier est sa ville natale.', 'Pontarlier'),
      ('Claire DE FABRE Gray est sa ville natale.', 'Gray'),
      ('Claire LE FORT Ornans le 4 mai.', 'Ornans'),
      ('Claire LE FORT Arbois pour la consultation.', 'Arbois'),
      ('Claire LE FORT Luxeuil-les-Bains est sa ville natale.', 'Luxeuil'),
      ('Claire LE FORT Poligny le 4 mai.', 'Poligny'),
    ]) {
      test(texte, () => masque(texte, mot));
    }
    test('forme de lieu explicite : le lieu n\'est pas touché par la règle',
        () async {
      // Le mot collé au nom est « née » (minuscule) : la règle n'ajoute rien.
      final r = await Ecluse.redact('Claire LE FORT née à Lure en 1950.');
      expect(Ecluse.restore(r.maskedText, r.mapping),
          'Claire LE FORT née à Lure en 1950.');
    });
  });

  // Reprise 4/5 (décision 94, sonde #826, 3e passage) : « Nir », « Adeli »,
  // « Date » et « Samu » sont des prénoms de
  // `first_names.txt.gz` : derrière un nom, ils restent masqués comme sur `main`
  // (40 régressions de la sonde : 4 mots x 10 formes, toutes rejouées ici).
  group('prénoms rares de first_names.txt.gz : masqués derrière un nom', () {
    for (final mot in const ['Nir', 'Adeli', 'Date', 'Samu']) {
      for (final texte in [
        'Claire LE FORT $mot, née le 03/04/1950',
        'Lucie DU BOIS $mot\n12 rue des Lilas, 70000 Vesoul',
        'Patient : Claire LE FORT $mot',
        'Claire LE FORT $mot est venue.',
        'Claire LE FORT\u00A0$mot est venue.',
        'Mme Claire LE FORT $mot est venue.',
        'Claire LE FORT $mot, épouse Martin, tél 06 12 34 56 78',
        'Claire LE FORT $mot, née le 03/04/1950 à Vesoul',
        'Claire LE FORT $mot.',
        'LE FORT $mot, Claire',
      ]) {
        test(texte.replaceAll('\n', ' / '), () => masque(texte, mot));
      }
    }
  });

  // Les étiquettes qui sont aussi un patronyme ou un prénom INSEE (Tel, Mail,
  // Née, Né, Lieu, Prenom, Chambre) en sont retirées : masquées comme sur `main`.
  group('étiquettes de formulaire : lisibles, donnée masquée', () {
    for (final (texte, etiquette, donnee) in const [
      ('Claire LE FORT Adresse 12 rue des Lilas', 'Adresse', 'rue des Lilas'),
      ('Claire LE FORT Téléphone 06 12 34 56 78', 'Téléphone', '06 12 34 56'),
      (
        'Claire DE FABRE Courriel a.b@exemple.invalid',
        'Courriel',
        'a.b@exemple.invalid'
      ),
      ('Claire DU BOIS Service cardiologie', 'Service', 'ZZZZ'),
      ('Claire DU BOIS Chambre 116', 'Chambre', 'ZZZZ'),
      ('Claire LE GALL Lit 12', 'Lit', 'ZZZZ'),
      ('Claire LE GALL Ipp 123456', 'Ipp', '123456'),
      ('Claire LE GALL Rpps', 'Rpps', 'ZZZZ'),
      ('Claire LE GALL Finess', 'Finess', 'ZZZZ'),
      // Casse de titre des étiquettes de naissance (relevé de la sonde sur #812).
      ('Claire LE GALL Nom de naissance', 'Nom', 'ZZZZ'),
    ]) {
      // 'ZZZZ' : pas de donnée que `main` détecte (une date seule, un numéro de
      // chambre ne sont pas masqués) ; seule la lisibilité de l'étiquette compte.
      test(texte, () async {
        await lisible(texte, etiquette);
        if (donnee != 'ZZZZ') await masque(texte, donnee);
      });
    }
  });

  group('mots d\'usage, établissements, sigles : lisibles', () {
    for (final (texte, mot) in const [
      ('Claire LE GALL Rapport du jour.', 'Rapport'),
      ('Claire DU BOIS Synthèse à revoir.', 'Synthèse'),
      ('Claire DU BOIS Hospitalisation du jour.', 'Hospitalisation'),
      ('Claire DU BOIS Ordonnance prévue.', 'Ordonnance'),
      ('Claire DU BOIS Prescription prévue.', 'Prescription'),
      ('Claire DE FABRE Atelier de proximité.', 'Atelier'),
      ('Claire DE FABRE Préfecture du secteur.', 'Préfecture'),
      ('Claire DE FABRE Tribunal informé.', 'Tribunal'),
      ('Claire DE FABRE Gendarmerie à contacter.', 'Gendarmerie'),
      ('Claire DE FABRE Institut de proximité.', 'Institut'),
      ('Claire LE ROUX Savs de secteur.', 'Savs'),
      ('Claire LE ROUX Sessad informé.', 'Sessad'),
      ('Claire LE ROUX Ifsi à relancer.', 'Ifsi'),
    ]) {
      test(texte, () => lisible(texte, mot));
    }
  });

  // Les gains de P2-456 restent masqués (aucun patronyme n'est dans les listes).
  group('gains de P2-456 conservés', () {
    for (final (texte, mot) in const [
      ('Claire LE FORT Dupont a été admise hier.', 'Dupont'),
      ('Claire DE FABRE Bruriane sort demain.', 'Bruriane'),
      ('Claire VAN DER BERG Dubois est sortie.', 'Dubois'),
      ('Julien LE GALL Verneluot est parti.', 'Verneluot'),
    ]) {
      test(texte, () => masque(texte, mot));
    }
  });

  test('coût linéaire : « Claire LE FORT Adresse Bilan Pontarlier » répété',
      () async {
    await expectCroissanceLineaire((k) async {
      final t = 'Claire LE FORT Adresse Bilan Pontarlier Savs. ' * k;
      final r = await Ecluse.redact(t);
      expect(Ecluse.restore(r.maskedText, r.mapping), t);
    }, n: 300);
  });
}
