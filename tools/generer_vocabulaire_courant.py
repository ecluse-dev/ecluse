#!/usr/bin/env python3
"""Fabrique `vocabulaire_courant.dart` : les mots ordinaires du français.

Source : les textes du dépôt lui-même (documentation, commentaires, gabarits
synthétiques), sans fichier extérieur. Un mot est retenu s'il est écrit en
minuscules dans trois fichiers au moins, plus souvent en minuscules qu'avec une
capitale, et s'il n'est ni un nom de famille ni un prénom des fichiers de
l'Insee : rendre un tel mot lisible ne peut pas montrer un nom connu.

Un second fichier reçoit les mots retenus par le même filtre mais qui sont
aussi des noms ou des prénoms (P2-1344) : « Comité », « Bilan ». Une règle qui
masque davantage les laisse comme ils étaient.

Usage, à la racine : python3 tools/generer_vocabulaire_courant.py

Avec `--noms-communs` (P2-1404), les textes du dépôt ne sont pas relus : les
mots déjà versés restent, [NOMS_COMMUNS] s'y ajoute, et le second fichier n'est
pas touché. Une reconstruction complète retire des mots au fil des textes.
"""
import collections
import glob
import gzip
import re
import sys
import textwrap
import unicodedata

SORTIE = 'packages/ecluse_redact/lib/src/heuristics/vocabulaire_courant.dart'
# P2-1344 : les mots écartés du premier fichier parce qu'ils sont aussi des noms.
SORTIE_AMBIGUS = 'packages/ecluse_redact/lib/src/heuristics/vocabulaire_ambigu.dart'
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
voisin amie marraine parrain tutrice nièce locataire acheteur
assuré consommateur abonné adhérent redevable solvable fidélisé démarché
livré remboursé facturé relancé prospecté régulier occasionnel fenêtre
armoire assiette balcon bassine bouteille brosse canapé casquette ceinture
chaussette chemise couverture cuillère écharpe fourchette gamelle gilet lampe
manteau matelas miroir montre oreiller panier parapluie peigne pantalon
pantoufle peluche poubelle poupée pyjama rasoir rideau robe serviette
tabouret tasse télécommande tiroir trousse valise veste
abcès acouphène agitation agnosie algie allergie alopécie amnésie amyotrophie
anémie anévrisme angine angoisse ankylose anorexie anxiété aphasie aphte apnée
apraxie arthrite arthrose ascite asthénie asthme ataxie athérome atrophie
bradycardie bronchite brûlure bursite calcul cancer candidose cardiopathie
cataracte cécité céphalée cholestérol cirrhose colique colite collapsus coma
commotion confusion conjonctivite constipation contracture contusion
convulsion coqueluche coronaropathie coxarthrose crampe cyanose cyphose
cystite déglutition délire démence dénutrition dépression dermatite
dermatose déshydratation désorientation diabète diarrhée diplopie
diverticule diverticulite douleur dyslexie dyslipidémie dysphagie dysphasie
dyspnée dysurie ecchymose eczéma embolie emphysème encéphalite énurésie
épilepsie épistaxis érythème escarre étourdissement fibrillation fibrome
fibromyalgie fièvre fissure fistule fracture gangrène gastrite gelure
gingivite glaucome goitre gonalgie gonarthrose gonflement grippe
hallucination hématome hématurie hémiplégie hémorragie hémorroïde hépatite
hernie herpès hypercholestérolémie hyperglycémie hypertension hyperthermie
hyperthyroïdie hypoglycémie hypotension hypothermie hypothyroïdie ictère
impétigo incontinence infarctus infection inflammation insomnie insuffisance
intertrigo intoxication ischémie kyste leucémie lombalgie lordose lumbago
lupus luxation lymphome lymphoedème macération malaise malnutrition mélanome
méningite métastase migraine mucite mycose myopathie myopie nausée nécrose
néphrite neuropathie névralgie névrose obésité oedème ostéoporose otite
palpitation pancréatite paralysie paraplégie paresthésie pelade péritonite
phlébite phlyctène phobie pleurésie pneumonie pneumopathie polyarthrite
polypathologie presbytie prostatite prurit pseudarthrose psoriasis psychose
pyélonéphrite rachitisme rétention rhinite rhumatisme rhume rougeole rubéole
saignement sarcopénie schizophrénie sciatique scoliose sepsis septicémie
sinusite spasticité stéatose sténose surdité syncope syphilis tachycardie
tendinite tétanos tétraplégie thrombose thyroïdite toux tremblement
trisomie tuberculose tumeur ulcère urétrite urticaire varicelle varice
vascularite vertige vitiligo vomissement zona sévère modéré discret bénin
malin aigu chronique récurrent transitoire bilatéral unilatéral infecté
surinfecté cicatrisé cicatrisant suintant purulent hémorragique oedématié
hyperthermique hypotherme polymédiqué appareillé perfusé sondé trachéotomisé
dialysé transfusé vacciné opéré plâtré contentionné sédaté extubé intubé
'''


# P2-1404 : noms communs concrets qu'une documentation technique n'écrit pas,
# et qu'on lit devant une marque ou un lieu en capitales (« Imprimante X »).
# Écrits d'après la langue ; passés au même filtre de l'Insee que les autres.
NOMS_COMMUNS = '''
imprimante scanner routeur onduleur projecteur cartouche microphone rallonge
multiprise ventilateur radiateur climatiseur humidificateur déshumidificateur
aspirateur monobrosse escabeau échafaudage tournevis taille-haie disjoncteur
interrupteur ampoule luminaire plafonnier lampadaire applique néons vanne
clapet robinetterie tuyau tuyauterie canalisation gouttière raccord manchon
collier boulonnerie visserie écrou rondelle goupille rivet charnière gâche
verrou loquet targette poignée portillon portique tourniquet barrière
garde-corps rambarde congélateur réfrigérateur lave-linge lavelinge sèchelinge
lave-vaisselle bouilloire cafetière théière mixeur rôtissoire cocotte
casserole poêle faitout marmite passoire écumoire louche spatule fouet rouleau
planche saladier ramequin pichet carafe soucoupe nappe napperon torchon
essuie-mains hygromètre baromètre manomètre voltmètre ampèremètre débitmètre
télémètre pendule horloge minuterie paravent cloison claustra moustiquaire
persienne jalousie volet lambris plinthe moulure carrelage faïence dallage
moquette linoléum revêtement enduit mastic silicone colle vernis peinture
diluant solvant décapant lasure pinceau taloche truelle maillet massette burin
ciseau rabot lime râpe étau serre-joint équerre niveau fil-à-plomb cordeau
mètre pelle pioche bêche râteau binette fourche sécateur cisaille arrosoir
brouette jardinière bac pot terreau compost paillage engrais désherbant balai
balayette serpillière éponge lavette chiffon plumeau seau bassine bidon flacon
vaporisateur pulvérisateur détartrant dégraissant désodorisant désinfectant
détergent assouplissant lessive javel coton cotons robinet embout conteneur
rideau voilage store tapis paillasson bouton fermeture agrafe épingle aiguille
bobine tissu étoffe laine toile feutrine cuir caoutchouc plastique carton
contreplaqué aggloméré métal ferraille inox aluminium laiton cuivre zinc acier
fonte ciment béton mortier plâtre parpaing brique tuile ardoise gravier sable
gravats déchets ordures encombrants recyclage timbre tampon encreur stylo
crayon feutre gomme taille-crayon ciseaux cutter adhésif trombone punaise
élastique attache pince gommette chevalet aimant étagère rayonnage armoire
caisson tiroir corbeille poubelle relieuse massicot spirale sous-main
repose-pieds pupitre lutrin estrade comptoir guichet établi desserte console
banc canapé pouf buffet bahut commode étendoir séchoir escalier ordinateur
portable clavier souris écran moniteur tablette liseuse disquette clé disque
mémoire processeur carte câble cordon fiche prise modem antenne parabole
téléviseur télécommande enceinte casque écouteurs oreillettes micro caméra
webcam objectif trépied télécopieur fax standard combiné interphone visiophone
sonnette alarme sirène détecteur capteur extincteur borne terminal caisse
tiroir-caisse fontaine camionnette fourgonnette autocar autobus tramway métro
scooter cyclomoteur moto motocyclette trottinette tricycle remorque
semi-remorque benne hayon rampe pneu pneumatique enjoliveur essieu embrayage
courroie alternateur carburateur échappement pare-choc pare-brise pare-soleil
essuie-glace rétroviseur phare clignotant klaxon airbag rehausseur galerie
attelage cric manivelle triangle gazole essence huile antigel lubrifiant péage
remise appentis préau auvent verrière véranda terrasse balcon perron parvis
parking stationnement itinéraire feuille-de-route aéroport aérogare
embarcadère débarcadère quai station halte terminus caddie diable transpalette
élévateur palan treuil poulie corde chaîne sangle arrimage bâche filet cale
calage craie règle compas globe mappemonde jeton dé cube puzzle quille ballon
cerceau raquette volant crosse palet boule bille toupie instrument tambourin
xylophone flûte guitare piano orgue gouache aquarelle pastel fusain glaise
argile pâte modelage cuisson cuisinière fourneau four micro-ondes évier
paillasse crédence égouttoir essoreuse presse-agrumes balance doseur entonnoir
ouvre-boîte tire-bouchon trancheuse pétrin laminoir moule emporte-pièce poche
douille tamis couvercle bocal conserve barquette film papier sopalin
essuie-tout dessous-de-plat manique gantelet toque
'''


def plie(mot):
    mot = mot.replace('œ', 'oe').replace('æ', 'ae')
    return ''.join(c for c in unicodedata.normalize('NFD', mot)
                   if unicodedata.category(c) != 'Mn')


def colonne(fichier):
    with gzip.open(ASSETS + fichier, 'rt', encoding='utf-8') as f:
        return {plie(l.split('\t')[0].strip()).upper() for l in f}


def noms_communs(noms):
    """[NOMS_COMMUNS] et leurs pluriels, sauf les noms et prénoms de l'Insee.

    Un mot qu'un « s », un « e » ou un « es » ajouté transforme en nom de
    l'Insee est écarté aussi : `estMotCourant` lit les mots accordés.
    """
    retenus = set()
    for mot in NOMS_COMMUNS.split():
        if not mot.isalpha():
            continue
        for forme in (plie(mot), plie(mot + 's')):
            if not any((forme + fin).upper() in noms
                       for fin in ('', 's', 'e', 'es')):
                retenus.add(forme)
    return retenus


def deja_verses():
    """Les mots du fichier versé, que `dart format` ait regroupé les lignes ou non."""
    with open(SORTIE, encoding='utf-8') as f:
        source = f.read()
    liste = source[source.index('...('):source.index('.split(')]
    return set(''.join(re.findall(r"'([^']*)'", liste)).split())


DOC = ('/// Mots ordinaires du français, minuscules sans accent, absents des fichiers\n'
       "/// des noms et des prénoms de l'Insee (décision 318). Une règle qui masque le\n"
       "/// mot suivant (« la famille x ») les laisse lisibles.\n")


def main():
    noms = colonne('patronymes_effectifs.tsv.gz')
    noms |= colonne('first_names_effectifs.tsv.gz')
    noms |= colonne('first_names.txt.gz')
    if '--noms-communs' in sys.argv[1:]:
        mots = sorted(deja_verses() | noms_communs(noms))
        ecrit(SORTIE, 'vocabulaireCourant', mots, DOC)
        print(len(mots), 'mots')
        return
    bas = collections.Counter()
    haut = collections.Counter()
    fichiers = collections.defaultdict(set)
    chemins = (glob.glob('**/*.md', recursive=True)
               + glob.glob('packages/*/lib/**/*.dart', recursive=True)
               + glob.glob('bench/*.py'))
    for chemin in sorted(chemins):
        if chemin in (SORTIE, SORTIE_AMBIGUS):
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
    ordinaires = sorted(m for m in bas
                        if len(fichiers[m]) >= 3 and haut[m] < bas[m])
    mots = [m for m in ordinaires if m.upper() not in noms]
    ambigus = [m for m in ordinaires if m.upper() in noms]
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
    mots = sorted(set(mots) | noms_communs(noms))
    ecrit(SORTIE, 'vocabulaireCourant', mots, DOC)
    ecrit(SORTIE_AMBIGUS, 'motsOrdinairesAussiNoms', ambigus,
          '/// Mots que les textes du dépôt écrivent comme des mots ordinaires et qui\n'
          "/// sont aussi des noms ou des prénoms de l'Insee, minuscules sans accent\n"
          '/// (P2-1344). Devant un NOM en capitales, ils ne sont pas pris pour un prénom.\n')
    print(len(mots), 'mots,', len(ambigus), 'mots aussi noms')


def ecrit(sortie, variable, mots, doc):
    lignes = textwrap.wrap(' '.join(mots), 74, break_on_hyphens=True)
    with open(sortie, 'w', encoding='utf-8') as f:
        f.write('// Fichier fabriqué par `tools/generer_vocabulaire_courant.py` :\n'
                '// ne pas modifier à la main.\n\n'
                + doc +
                'final Set<String> %s = {\n'
                "  ...(\n" % variable)
        for i, l in enumerate(lignes):
            f.write("    '%s%s'\n" % (l, ' ' if i < len(lignes) - 1 else ''))
        f.write("  )\n      .split(' '),\n};\n")


if __name__ == '__main__':
    main()
