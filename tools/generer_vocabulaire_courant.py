#!/usr/bin/env python3
"""Fabrique `vocabulaire_courant.dart` : les mots ordinaires du français.

Source : les textes du dépôt lui-même (documentation, commentaires, gabarits
synthétiques), sans fichier extérieur. Un mot est retenu s'il est écrit en
minuscules dans trois fichiers au moins, plus souvent en minuscules qu'avec une
capitale, et s'il n'est ni un nom de famille ni un prénom des fichiers de
l'Insee : rendre un tel mot lisible ne peut pas montrer un nom connu.

Usage, à la racine : python3 tools/generer_vocabulaire_courant.py
"""
import collections
import glob
import gzip
import re
import textwrap
import unicodedata

SORTIE = 'packages/ecluse_redact/lib/src/heuristics/vocabulaire_courant.dart'
ASSETS = 'packages/ecluse_reference/assets/'


# Adjectifs et noms qui décrivent une personne, un proche ou un client, rares
# dans une documentation technique. Écrits d'après la langue ; passés au même
# filtre de l'Insee que les autres.
COMPLEMENT = '''
abattu accablé accueillant acharné admirable affaibli affamé affligé agacé
agile agité aigri aimant allongé alité ambitieux amer amical amusant anéanti
angoissé anxieux apaisé apathique arrogant assidu assoupi assoiffé attachant
attentif attentionné attristé autoritaire autonome bagarreur bavard bienveillant
bizarre blessé boiteux boudeur bouleversé brillant bronchiteux bruyant brusque
brutal calme capricieux câlin charmant chaleureux chagriné colérique combatif
comblé compétent compréhensif conciliant confiant confus consciencieux content
contrarié convalescent coopératif coquin courageux courtois craintif créatif
curieux débiteur déçu débordé décidé découragé défaillant défiant dégoûté
délirant démuni dépassé dépendant déprimé dérangé désagréable désemparé
désobéissant désorienté désordonné dévoué difficile digne diligent directif
discipliné distant distrait docile doué douillet drôle dynamique ébranlé
écoeuré effacé effondré effrayé égaré égoïste émotif ému encombrant endeuillé
endormi énergique énervé ennuyé enrhumé enthousiaste épanoui éprouvé épuisé
étourdi étonné évasif excité exigeant expressif extraverti fâché farouche
fatigué fébrile ferme fiévreux flegmatique fragile franc frileux frustré
fugueur furieux gaucher gêné généreux grabataire grincheux grognon guéri
habile handicapé hargneux hésitant honnête honteux hospitalier hostile humilié
hypotendu hypertendu imaginatif impatient imprévisible impulsif inattentif
incontinent indécis indépendant indifférent indiscipliné infatigable inoccupé
insomniaque instable intelligent introverti irritable isolé jaloux joueur
jovial joyeux lassé logé lucide lunatique malentendant malheureux malvoyant
maladroit maniaque matinal maussade méfiant mécontent mélancolique menaçant
méticuleux minutieux modeste moqueur motivé muet mutique mystérieux naïf
nauséeux nerveux nostalgique obéissant obèse obstiné opposant ordonné
orgueilleux orphelin paisible paniqué paralysé paresseux passif patient peiné
pensif perdu persévérant perturbé pessimiste peureux plaintif pleureur poli
polyvalent ponctuel populaire possessif pressé prévenant promu prostré
prudent rancunier rassuré ravi rebelle réconforté réfractaire renfermé
reposé réservé résigné respectueux rêveur rieur ronchon rusé sédentaire
sensible serein sérieux serviable sévère silencieux sincère sociable soigneux
solitaire somnolent songeur soucieux souffrant souffreteux soulagé souriant
sournois stable stressé studieux surexcité surmené susceptible taciturne
taquin téméraire tenace terrifié têtu tolérant tonique tourmenté traumatisé
travailleur tremblant turbulent vexé vigilant vigoureux violent volontaire
voûté vulnérable aisé recomposé désuni endetté expatrié nombreux soudé uni
voisin amie marraine parrain tutrice belle-mère nièce locataire acheteur
assuré consommateur abonné adhérent redevable solvable fidélisé démarché
livré remboursé facturé relancé prospecté régulier occasionnel fenêtre
armoire assiette balcon bassine bouteille brosse canapé casquette ceinture
chaussette chemise couverture cuillère écharpe fourchette gamelle gilet lampe
manteau matelas miroir montre oreiller panier parapluie peigne pantalon
pantoufle peluche poubelle poupée pyjama rasoir rideau robe serviette
tabouret tasse télécommande tiroir trousse valise veste
'''


def plie(mot):
    mot = mot.replace('œ', 'oe').replace('æ', 'ae')
    return ''.join(c for c in unicodedata.normalize('NFD', mot)
                   if unicodedata.category(c) != 'Mn')


def colonne(fichier):
    with gzip.open(ASSETS + fichier, 'rt', encoding='utf-8') as f:
        return {plie(l.split('\t')[0].strip()).upper() for l in f}


def main():
    noms = colonne('patronymes_effectifs.tsv.gz')
    noms |= colonne('first_names_effectifs.tsv.gz')
    noms |= colonne('first_names.txt.gz')
    bas = collections.Counter()
    haut = collections.Counter()
    fichiers = collections.defaultdict(set)
    chemins = (glob.glob('**/*.md', recursive=True)
               + glob.glob('packages/*/lib/**/*.dart', recursive=True)
               + glob.glob('bench/*.py'))
    for chemin in sorted(chemins):
        if chemin == SORTIE:
            continue
        with open(chemin, encoding='utf-8') as f:
            texte = f.read()
        for m in re.finditer(r"(?<![\w'’./_-])[^\W\d_]{4,}(?![\w_./-])", texte):
            mot = m[0]
            if mot.islower():
                bas[plie(mot)] += 1
                fichiers[plie(mot)].add(chemin)
            elif mot[0].isupper():
                haut[plie(mot.lower())] += 1
    mots = sorted(m for m in bas
                  if len(fichiers[m]) >= 3 and haut[m] < bas[m]
                  and m.upper() not in noms)
    # Un adjectif s'accorde : « serein », « sereine », « joyeuse ».
    for mot in COMPLEMENT.split():
        formes = {mot, mot + 'e', mot + 's', mot + 'es'}
        if mot.endswith('eux'):
            formes |= {mot[:-1] + 'se', mot[:-1] + 'ses'}
        if mot.endswith('eur'):
            formes |= {mot[:-1] + 'se', mot[:-1] + 'ses'}
        if mot.endswith('if'):
            formes |= {mot[:-1] + 've', mot[:-1] + 'ves'}
        if mot.endswith('ier'):
            formes |= {mot[:-2] + 'ère', mot[:-2] + 'ères'}
        mots += [plie(f) for f in formes if plie(f).upper() not in noms]
    mots = sorted(set(mots))
    lignes = textwrap.wrap(' '.join(mots), 74)
    with open(SORTIE, 'w', encoding='utf-8') as f:
        f.write('// Fichier fabriqué par `tools/generer_vocabulaire_courant.py` :\n'
                '// ne pas modifier à la main.\n\n'
                '/// Mots ordinaires du français, minuscules sans accent, absents des fichiers\n'
                "/// des noms et des prénoms de l'Insee (décision 318). Une règle qui masque le\n"
                "/// mot suivant (« la famille x ») les laisse lisibles.\n"
                'final Set<String> vocabulaireCourant = {\n'
                "  ...(\n")
        for i, l in enumerate(lignes):
            f.write("    '%s%s'\n" % (l, ' ' if i < len(lignes) - 1 else ''))
        f.write("  )\n      .split(' '),\n};\n")
    print(len(mots), 'mots')


if __name__ == '__main__':
    main()
