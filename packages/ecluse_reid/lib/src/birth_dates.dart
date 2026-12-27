import 'age_bands.dart';
import 'qi.dart';

/// Date de naissance validée (calendrier grégorien). Sert à dériver un âge et à
/// générer l'échelle de dates (P2-17, spec P2-07 §§ 2.1 et 2.2).
///
/// Ne lit jamais l'horloge : toute dérivation reçoit sa date de référence.
final class BirthDate {
  /// Lève [ArgumentError] pour une date qui n'existe pas (mois hors 1-12,
  /// 31 avril, 29 février d'une année non bissextile, année < 1).
  BirthDate(this.year, this.month, this.day) {
    // Le nom du paramètre et le motif, jamais la composante reçue : c'est un
    // morceau d'une date de naissance (P2-170). `ArgumentError.value`
    // l'écrivait dans le message.
    if (year < 1) throw ArgumentError('au moins 1', 'year');
    if (month < 1 || month > 12) {
      throw ArgumentError('entre 1 et 12', 'month');
    }
    if (day < 1 || day > _daysIn(year, month)) {
      throw ArgumentError('jour inexistant ce mois-ci', 'day');
    }
  }

  final int year;
  final int month;
  final int day;

  @override
  bool operator ==(Object other) =>
      other is BirthDate &&
      other.year == year &&
      other.month == month &&
      other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);

  /// Aucune composante : une date de naissance exacte est un
  /// quasi-identifiant fort, et un `toString` finit dans un journal (P2-170).
  /// Qui a besoin de la date lit [year], [month] et [day].
  @override
  String toString() => 'BirthDate(date non affichée)';
}

bool _isLeap(int year) => (year % 4 == 0 && year % 100 != 0) || year % 400 == 0;

int _daysIn(int year, int month) => switch (month) {
      2 => _isLeap(year) ? 29 : 28,
      4 || 6 || 9 || 11 => 30,
      _ => 31,
    };

/// Date de référence : (année, mois, jour).
typedef ReferenceDate = (int year, int month, int day);

/// Âge en années révolues de [birth] à la date [reference], fournie par
/// l'appelant (jamais l'horloge système : les résultats sont reproductibles).
///
/// Le jour de l'anniversaire, l'âge change. Une naissance un 29 février a son
/// anniversaire le 1er mars les années non bissextiles. Lève [ArgumentError]
/// si [reference] est invalide ou antérieure à la naissance.
int ageOn(BirthDate birth, ReferenceDate reference) {
  final (ry, rm, rd) = reference;
  // Valide la date de référence avec les mêmes règles que la naissance.
  final ref = BirthDate(ry, rm, rd);
  final reached = _compare(ref, birth);
  if (reached < 0) {
    throw ArgumentError.value(
        reference, 'reference', 'antérieure à la date de naissance');
  }
  var age = ref.year - birth.year;
  if (!_birthdayReached(birth, ref)) age -= 1;
  return age;
}

/// Les deux âges possibles, à la date [reference], de qui est né en [year]
/// sans que le jour soit connu (P2-1514) : (âge avant l'anniversaire, âge
/// après). Toujours deux âges, même au 31 décembre : l'année seule ne donne
/// jamais un âge exact. `null` si [year] est après la référence ou donne un
/// âge au-delà de [seniorMaxAgeCap].
AgeRange? agesFromBirthYear(int year, ReferenceDate reference) {
  final age = reference.$1 - year;
  if (age < 0 || age > seniorMaxAgeCap) return null;
  return (age == 0 ? 0 : age - 1, age);
}

int _compare(BirthDate a, BirthDate b) {
  if (a.year != b.year) return a.year - b.year;
  if (a.month != b.month) return a.month - b.month;
  return a.day - b.day;
}

bool _birthdayReached(BirthDate birth, BirthDate ref) {
  var month = birth.month;
  var day = birth.day;
  // Anniversaire d'un 29 février en année non bissextile : le 1er mars.
  if (month == 2 && day == 29 && !_isLeap(ref.year)) {
    month = 3;
    day = 1;
  }
  if (ref.month != month) return ref.month > month;
  return ref.day >= day;
}

/// Paliers de généralisation d'une date de naissance, du plus précis au retrait
/// (`CONCEPTION_BOUCLE.md`, « Date »). Chaque passage au palier suivant est
/// irréversible ; le moteur ne l'applique jamais de lui-même.
enum DateRung { exacte, moisAnnee, annee, decennie, retrait }

/// Palier suivant, ou `null` après le retrait.
DateRung? nextDateRung(DateRung rung) => switch (rung) {
      DateRung.exacte => DateRung.moisAnnee,
      DateRung.moisAnnee => DateRung.annee,
      DateRung.annee => DateRung.decennie,
      DateRung.decennie => DateRung.retrait,
      DateRung.retrait => null,
    };

/// Représentation de [birth] à un [rung] donné : `JJ/MM/AAAA`, `MM/AAAA`,
/// `AAAA`, `AAAA-AAAA` (décennie) ou [qiRetraitValue].
String formatBirthDate(BirthDate birth, DateRung rung) {
  String two(int n) => n.toString().padLeft(2, '0');
  switch (rung) {
    case DateRung.exacte:
      return '${two(birth.day)}/${two(birth.month)}/${birth.year}';
    case DateRung.moisAnnee:
      return '${two(birth.month)}/${birth.year}';
    case DateRung.annee:
      return '${birth.year}';
    case DateRung.decennie:
      final lo = (birth.year ~/ 10) * 10;
      return '$lo-${lo + 9}';
    case DateRung.retrait:
      return qiRetraitValue;
  }
}

/// Seuil du palier « grands âges » (décision P2-07, `DECISIONS.md`).
const int oldestAgeThreshold = 85;

/// Tranche « 85 et plus » ou « 0 à 84 » contenant [age]. Les grands âges sont
/// fortement ré-identifiants (peu d'individus) : le palier évite de passer par
/// des tranches de 5 ou 10 ans qui isoleraient encore quelques personnes.
AgeRange oldestBand(int age) => age >= oldestAgeThreshold
    ? (oldestAgeThreshold, seniorMaxAgeCap)
    : (0, oldestAgeThreshold - 1);
