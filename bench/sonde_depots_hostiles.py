"""Sonde P2-730 : dépôts hostiles générés contre `POST /api/ingest` de la démo.

Type `mesure` : ce script constate, il ne corrige rien et n'est pas un test de
CI (un dépôt lent y ferait échouer une machine chargée sans défaut nouveau).

Pourquoi le vrai serveur et pas `ingestFile` seul : la démo n'a qu'un isolat,
donc un dépôt lent gèle toutes les routes, et le décodage JSON et base64 compte
aussi dans la mémoire. Pour chaque dépôt, on relève la durée de la requête, la
mémoire résidente avant, son pic (`VmHWM`, remis à zéro par `clear_refs`) et le
motif rendu. Après un dépôt hors seuil (2 s ou 256 Mio de plus) ou qui a laissé
le tas agrandi, le serveur est relancé : le suivant ne paie pas pour lui.

Les cas sont synthétiques et déterministes (graine 730) : `ecrire` les refait à
l'identique. Réseau : 127.0.0.1 seulement. Linux seulement (`/proc`).

Usage :
  python3 bench/sonde_depots_hostiles.py liste
  python3 bench/sonde_depots_hostiles.py mesurer resultats.jsonl [filtre]
  python3 bench/sonde_depots_hostiles.py ecrire <cas> <dossier>
"""

import base64
import http.client
import json
import os
import random
import re
import signal
import socket
import struct
import subprocess
import sys
import tempfile
import time
import zlib

GRAINE = 730
PORT = 18732
DELAI_S = 90
SEUIL_S = 2.0
SEUIL_MIO = 256
MARGE_MIO = 48
MIO = 1024 * 1024
RACINE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DEMO = os.path.join(RACINE, "packages", "ecluse_demo")
PHRASE = "Mme Gaspardine Quintrandier est venue ce jour. "

W = 'xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"'
O = (
    'xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0" '
    'xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0" '
    'xmlns:table="urn:oasis:names:tc:opendocument:xmlns:table:1.0" '
    'xmlns:style="urn:oasis:names:tc:opendocument:xmlns:style:1.0"'
)
MIME_ODT = b"application/vnd.oasis.opendocument.text"


# --- Constructions ---------------------------------------------------------


def deflate(octets):
    c = zlib.compressobj(9, zlib.DEFLATED, -15)
    return c.compress(octets) + c.flush()


def zip_(entrees, taille=None, crc=None, methode=None, drapeau=0, nb=None, com=b""):
    """ZIP écrit à la main, pour pouvoir mentir sur un champ de l'en-tête.

    `entrees` : liste de (nom, contenu). Un contenu répété n'est compressé
    qu'une fois (des centaines d'entrées identiques restent rapides à écrire).
    """
    locaux, centraux, pos, cache = [], [], 0, {}
    for nom, contenu in entrees:
        n = nom.encode()
        if id(contenu) not in cache:
            cache[id(contenu)] = (deflate(contenu), zlib.crc32(contenu))
        data, somme = cache[id(contenu)]
        m = 8 if methode is None else methode
        s = somme if crc is None else crc
        t = len(contenu) if taille is None else taille
        commun = struct.pack(
            "<HHHHHIIIHH", 20, drapeau, m, 0, 33, s, len(data), t, len(n), 0
        )
        locaux.append(b"PK\x03\x04" + commun + n + data)
        centraux.append(
            b"PK\x01\x02" + struct.pack("<H", 20) + commun
            + struct.pack("<HHHII", 0, 0, 0, 0, pos) + n
        )
        pos += len(locaux[-1])
    centre = b"".join(centraux)
    total = len(entrees) if nb is None else nb
    fin = b"PK\x05\x06" + struct.pack(
        "<HHHHIIH", 0, 0, total & 0xFFFF, total & 0xFFFF, len(centre), pos, len(com)
    )
    return b"".join(locaux) + centre + fin + com


def docx_xml(corps):
    return f"<w:document {W}><w:body>{corps}</w:body></w:document>".encode()


def odt_xml(corps):
    return (
        f"<office:document-content {O}><office:body><office:text>{corps}"
        "</office:text></office:body></office:document-content>"
    ).encode()


def docx(corps, plus=(), **k):
    return zip_([("word/document.xml", docx_xml(corps)), *plus], **k)


def odt(corps, plus=(), **k):
    return zip_([("mimetype", MIME_ODT), ("content.xml", odt_xml(corps)), *plus], **k)


def par(t):
    return f"<w:p><w:r><w:t>{t}</w:t></w:r></w:p>"


def pdf(contenu, res="", plus=(), pages=1, filtre="/FlateDecode", data=None, page=""):
    """PDF minimal : catalogue, arbre, une police, `pages` pages de même contenu."""
    if data is None:
        data = zlib.compress(contenu, 9) if filtre else contenu
    objs = [
        b"<< /Type /Catalog /Pages 2 0 R >>",
        None,
        b"<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>",
        b"<< /Length %d %s >>\nstream\n" % (
            len(data), (f"/Filter {filtre}" if filtre else "").encode())
        + data + b"\nendstream",
        *plus,
    ]
    debut = len(objs) + 1
    objs[1] = (
        "<< /Type /Pages /Count %d /Kids [%s] >>"
        % (pages, " ".join(f"{debut + i} 0 R" for i in range(pages)))
    ).encode()
    for _ in range(pages):
        objs.append((
            "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Contents 4 0 R "
            f"/Resources << /Font << /F1 3 0 R >> {res} >> {page} >>"
        ).encode())
    b, pos = bytearray(b"%PDF-1.4\n"), []
    for i, o in enumerate(objs):
        pos.append(len(b))
        b += b"%d 0 obj\n" % (i + 1) + o + b"\nendobj\n"
    x = len(b)
    b += b"xref\n0 %d\n0000000000 65535 f \n" % (len(objs) + 1)
    b += b"".join(b"%010d 00000 n \n" % p for p in pos)
    b += b"trailer\n<< /Size %d /Root 1 0 R >>\nstartxref\n%d\n%%%%EOF\n" % (
        len(objs) + 1, x)
    return bytes(b)


TEXTE_PDF = b"BT /F1 12 Tf 50 700 Td (" + PHRASE.encode() + b") Tj ET\n"


def abime(r, octets):
    """Copie abîmée : octets changés, plage effacée, doublée, ou fin coupée."""
    b = bytearray(octets)
    if not b:
        return b""
    geste = r.randrange(5)
    if geste == 0:
        for _ in range(r.choice([1, 4, 32, 256])):
            b[r.randrange(len(b))] = r.randrange(256)
    elif geste == 1:
        del b[r.randrange(len(b)):]
    elif geste == 2:
        i = r.randrange(len(b))
        del b[i:i + r.randrange(1, 2000)]
    elif geste == 3:
        i = r.randrange(len(b))
        b[i:i] = b[i:i + r.randrange(1, 4000)] * r.randrange(1, 20)
    else:
        nombres = list(re.finditer(rb"\d+", bytes(b)))
        for m in sorted(r.sample(nombres, min(3, len(nombres))),
                        key=lambda m: -m.start()):
            b[m.start():m.end()] = r.choice(
                [b"0", b"-1", b"999999999", b"4294967296", b"1"])
    return bytes(b)


# --- Familles de cas : (nom, nom de fichier, fabrique d'octets) -------------


def familles():
    """Liste ordonnée et stable de tous les cas. Les octets sont fabriqués à la
    demande : les garder tous en mémoire coûterait plusieurs Gio."""
    cas = []

    def a(nom, fichier, f):
        cas.append((nom, fichier, f))

    # 1. Tailles : texte brut et formats texte structurés.
    for ext in ("txt", "md", "csv", "tsv", "json", "html", "xml"):
        for n in (0, 1, 1000, 100_000, 1 * MIO, 5 * MIO, 14 * MIO):
            a(f"taille/{ext}/{n}", f"d.{ext}",
              lambda n=n: (PHRASE.encode() * (n // len(PHRASE) + 1))[:n])
    for nom, motif in (("accents", "é".encode()), ("emoji", "😀".encode()),
                       ("sauts", b"\n"), ("controle", b"\x01"),
                       ("guillemets", b'"')):
        for n in (1 * MIO, 14 * MIO):
            a(f"contenu/{nom}/{n}", "d.txt", lambda n=n, m=motif: m * (n // len(m)))
    a("taille/txt/15Mio-1", "d.txt", lambda: b"a" * (15 * MIO - 200))
    a("taille/txt/16Mio", "d.txt", lambda: b"a" * (16 * MIO))
    for ext in ("zorbalet", "zip", "exe", ""):
        a(f"format/{ext or 'aucun'}", f"d.{ext}", lambda: PHRASE.encode() * 1000)
    a("nom/1Mio", "d." + "x" * MIO, lambda: b"a")
    a("nom/points", "." * MIO, lambda: b"a")

    # 2. XML profond ou large, dans un docx et un odt.
    tp = "<text:p>%s</text:p>" % PHRASE
    for n in (100, 10_000, 300_000, 1_000_000):
        a(f"xml/profond/docx/{n}", "d.docx",
          lambda n=n: docx("<w:a>" * n + par(PHRASE) + "</w:a>" * n))
        a(f"xml/profond/odt/{n}", "d.odt",
          lambda n=n: odt("<text:section>" * n + tp + "</text:section>" * n))
        a(f"xml/liste-profonde/odt/{n}", "d.odt",
          lambda n=n: odt("<text:list-item>" * n + tp + "</text:list-item>" * n))
        a(f"xml/tableaux-imbriques/docx/{n}", "d.docx",
          lambda n=n: docx("<w:tc>" * n + par(PHRASE) + "</w:tc>" * n))
        a(f"xml/non-ferme/docx/{n}", "d.docx", lambda n=n: docx("<w:a>" * n))
        a(f"xml/paragraphes/docx/{n}", "d.docx",
          lambda n=n: docx(par("a") * min(n, 1_500_000)))
        a(f"xml/vides/docx/{n}", "d.docx", lambda n=n: docx("<w:p/>" * n))
        a(f"xml/paragraphes/odt/{n}", "d.odt",
          lambda n=n: odt("<text:p>a</text:p>" * n))
        a(f"xml/fusion-64/docx/{n}", "d.docx", lambda n=n: docx(
            '<w:tr>' + '<w:tc><w:gridSpan w:val="64"/></w:tc>' * n + "</w:tr>"))
        a(f"xml/repetition-64/odt/{n}", "d.odt", lambda n=n: odt(
            '<table:table-cell table:number-columns-repeated="64"/>'
            * min(n, 800_000)))
        a(f"xml/entites/docx/{n}", "d.docx", lambda n=n: docx(par("&amp;" * n)))
        a(f"xml/esperluettes/docx/{n}", "d.docx", lambda n=n: docx(par("&#" * n)))
        a(f"xml/reference-longue/docx/{n}", "d.docx",
          lambda n=n: docx(par("&#" + "9" * n + ";")))
        a(f"xml/attribut-long/docx/{n}", "d.docx",
          lambda n=n: docx(f'<w:p a="{"x" * n}"/>' + par(PHRASE)))
        a(f"xml/commentaires/docx/{n}", "d.docx",
          lambda n=n: docx("<!---->" * n + par(PHRASE)))
        a(f"xml/doctype-crochets/docx/{n}", "d.docx", lambda n=n: zip_(
            [("word/document.xml", b"<!DOCTYPE a " + b"[" * n + b"]" * n + b">"
              + docx_xml(par(PHRASE)))]))
        a(f"xml/espaces-de-noms/docx/{n}", "d.docx", lambda n=n: zip_(
            [("word/document.xml",
              docx_xml(par(PHRASE) + f"<w:p {W}/>" * min(n, 500_000)))]))
        a(f"xml/blancs-xmlns/docx/{n}", "d.docx",
          lambda n=n: docx("<w:p xmlns" + " " * n + "x='a'/>" + par(PHRASE)))
        a(f"xml/cellule-longue/docx/{n}", "d.docx", lambda n=n: docx(
            "<w:tr><w:tc>" + par("a") * min(n, 1_500_000) + "</w:tc></w:tr>"))
    milliard = (
        '<!DOCTYPE l [<!ENTITY a "aaaaaaaaaa">'
        + "".join(f'<!ENTITY {chr(98 + i)} "{("&" + chr(97 + i) + ";") * 10}">'
                  for i in range(9)) + "]>").encode()
    a("xml/milliard-de-rires/docx", "d.docx",
      lambda: zip_([("word/document.xml", milliard + docx_xml(par("&j;")))]))
    a("xml/milliard-de-rires/odt", "d.odt", lambda: zip_(
        [("mimetype", MIME_ODT),
         ("content.xml", milliard + odt_xml("<text:p>&j;</text:p>"))]))

    # 3. Archives : trop denses, menteuses, imbriquées, à nombreuses entrées.
    for m in (1, 10, 25, 49, 51, 200):
        a(f"zip/dense-texte/docx/{m}Mio", "d.docx",
          lambda m=m: docx(par("a" * (m * MIO))))
        a(f"zip/dense-blancs/docx/{m}Mio", "d.docx",
          lambda m=m: docx(par(" " * (m * MIO))))
        a(f"zip/dense-texte/odt/{m}Mio", "d.odt",
          lambda m=m: odt("<text:p>" + "a" * (m * MIO) + "</text:p>"))
        a(f"zip/taille-menteuse/docx/{m}Mio", "d.docx",
          lambda m=m: docx(par("a" * (m * MIO)), taille=10))
    for n in (1, 5, 20, 60):
        for nom, octets in (("blancs", b" "), ("octets-hauts", b"\xff")):
            a(f"zip/parties-non-lues/docx/{nom}/{n}x49Mio", "d.docx",
              lambda n=n, o=octets: docx(par(PHRASE), plus=_parties(n, o * (49 * MIO))))
    a("zip/parties-non-lues/docx/runs-vides/5x40Mio", "d.docx",
      lambda: docx(par(PHRASE), plus=_parties(5, b"<w:t> </w:t>" * (40 * MIO // 12))))
    for m in (1, 10, 49):
        a(f"zip/styles-blancs/odt/{m}Mio", "d.odt",
          lambda m=m: odt(tp, plus=[("styles.xml", b" " * (m * MIO))]))
        a(f"zip/styles-entetes/odt/{m}Mio", "d.odt", lambda m=m: odt(tp, plus=[
            ("styles.xml", b"<style:header> </style:header>" * (m * MIO // 30))]))
    for n in (100, 5000, 60_000):
        a(f"zip/entrees/docx/{n}", "d.docx", lambda n=n: docx(
            par(PHRASE), plus=[(f"word/media/{i}", b"") for i in range(n)]))
        a(f"zip/entrees-homonymes/docx/{n}", "d.docx", lambda n=n: docx(
            par(PHRASE), plus=[("word/document.xml", b"x")] * n))
        a(f"zip/nombre-menteur/docx/{n}", "d.docx",
          lambda n=n: docx(par(PHRASE), nb=n))
    for prof in (1, 5, 50):
        a(f"zip/imbriquee/docx/{prof}", "d.docx",
          lambda p=prof: docx(par(PHRASE), plus=[("word/x.zip", _imbrique(p))]))
        a(f"zip/imbriquee-seule/docx/{prof}", "d.docx", lambda p=prof: _imbrique(p))
        a(f"zip/imbriquee-seule/odt/{prof}", "d.odt", lambda p=prof: _imbrique(p))
    for nom, k in (("crc-faux", {"crc": 1}), ("chiffree", {"drapeau": 1}),
                   ("methode-99", {"methode": 99}), ("methode-12", {"methode": 12}),
                   ("stored-menteur", {"methode": 0}),
                   ("taille-max", {"taille": 0xFFFFFFFF}),
                   ("commentaire-long", {"com": b"PK\x05\x06" * 16000})):
        a(f"zip/{nom}/docx", "d.docx", lambda k=k: docx(par(PHRASE), **k))
        a(f"zip/{nom}/odt", "d.odt", lambda k=k: odt(tp, **k))
    for m in (1, 14):
        a(f"zip/signatures/docx/{m}Mio", "d.docx",
          lambda m=m: b"PK\x03\x04" * (m * MIO // 4))
        a(f"zip/zeros/docx/{m}Mio", "d.docx",
          lambda m=m: b"PK\x03\x04" + bytes(m * MIO))

    # 4. PDF : flux denses, objets nombreux, structures profondes.
    for op, nom in ((b"q ", "q"), (b"(A) Tj ", "Tj"), (b"0 0 m 1 1 l S ", "trait"),
                    (b"[(A) -1 (B)] TJ ", "TJ"), (b" ", "blancs"), (b"1 ", "nombres"),
                    (b"[", "crochets"), (b"<<", "dictionnaires"), (b"(", "chaines"),
                    (b"/F1 1 Tf ", "Tf"), (b"BT ET ", "BT"), (b"%\n", "commentaires"),
                    (b"BI ID EI ", "image-en-ligne")):
        for m in (1, 8, 31, 33):
            a(f"pdf/operateurs/{nom}/{m}Mio", "d.pdf", lambda o=op, m=m: pdf(
                TEXTE_PDF + b"BT /F1 12 Tf " + o * (m * MIO // len(o))))
    for pages, m in ((10, 1), (10, 10), (100, 1), (200, 0), (201, 0), (5000, 0)):
        a(f"pdf/pages/{pages}x{m}Mio", "d.pdf", lambda p=pages, m=m: pdf(
            TEXTE_PDF + b"(A) Tj " * (m * MIO // 7), pages=p))
    for n in (1000, 100_000, 1_000_000):
        a(f"pdf/tableau-profond/{n}", "d.pdf", lambda n=n: pdf(
            TEXTE_PDF, page="/X " + "[" * n + "]" * n))
        a(f"pdf/dictionnaire-profond/{n}", "d.pdf", lambda n=n: pdf(
            TEXTE_PDF, page="/X " + "<</A " * n + "1" + ">>" * n))
        a(f"pdf/parentheses/{n}", "d.pdf", lambda n=n: pdf(
            TEXTE_PDF, page="/X " + "(" * n + ")" * n))
        a(f"pdf/cles/{n}", "d.pdf", lambda n=n: pdf(
            TEXTE_PDF, page=" ".join(f"/K{i} 1" for i in range(n))))
    for n in (1000, 30_000, 200_000):
        a(f"pdf/objets/{n}", "d.pdf",
          lambda n=n: pdf(TEXTE_PDF, plus=[b"<< /A 1 >>"] * n))
        a(f"pdf/annotations/{n}", "d.pdf", lambda n=n: pdf(
            TEXTE_PDF, page="/Annots [" + "5 0 R " * n + "]",
            plus=[b"<< /Type /Annot /Subtype /Text /Rect [0 0 1 1] >>"]))
    for k in (2, 5, 20):
        a(f"pdf/filtres-enchaines/{k}", "d.pdf", lambda k=k: pdf(
            b"", filtre="[" + "/FlateDecode " * k + "]",
            data=_enchaine(TEXTE_PDF, k)))
        a(f"pdf/filtres-enchaines-dense/{k}", "d.pdf", lambda k=k: pdf(
            b"", filtre="[" + "/FlateDecode " * k + "]",
            data=_enchaine(TEXTE_PDF + b" " * (100 * MIO), k)))
    for f, d in (("/LZWDecode", b"\x80\x0b\x60\x50\x22\x0c\x0c\x85\x01" * 100_000),
                 ("/ASCIIHexDecode", b"20" * (7 * MIO) + b">"),
                 ("/ASCII85Decode", b"z" * (7 * MIO) + b"~>"),
                 ("/RunLengthDecode", b"\x81 " * (3 * MIO) + b"\x80")):
        a(f"pdf/filtre{f}", "d.pdf", lambda f=f, d=d: pdf(b"", filtre=f, data=d))
    for n in (10, 1000):
        a(f"pdf/formulaires-chaine/{n}", "d.pdf", lambda n=n: pdf(
            TEXTE_PDF + b"/X Do", res="/XObject << /X 5 0 R >>",
            plus=[_formulaire(6 + i if i + 1 < n else 5) for i in range(n)]))
    for m in (1, 14):
        a(f"pdf/entete-seul/{m}Mio", "d.pdf", lambda m=m: b"%PDF-1.4\n" + b" " * (m * MIO))
        a(f"pdf/obj-sans-fin/{m}Mio", "d.pdf",
          lambda m=m: b"%PDF-1.4\n" + b"1 0 obj\n" * (m * MIO // 8))
        a(f"pdf/startxref/{m}Mio", "d.pdf",
          lambda m=m: b"%PDF-1.4\n" + b"startxref\n0\n" * (m * MIO // 12))
        a(f"pdf/type-page/{m}Mio", "d.pdf", lambda m=m: pdf(
            TEXTE_PDF) + b"%" + b"/Type /Page " * (m * MIO // 12))
        a(f"pdf/zeros/{m}Mio", "d.pdf", lambda m=m: pdf(TEXTE_PDF) + bytes(m * MIO))

    # 5. Copies abîmées (tirage à graine fixe) des PDF du banc et d'archives.
    dossier = os.path.join(RACINE, "bench", "pdf")
    bases = [(n, "pdf") for n in sorted(os.listdir(dossier)) if n.endswith(".pdf")]
    bases += [("genere.docx", "docx"), ("genere.odt", "odt")]
    for i in range(240):
        base, ext = bases[i % len(bases)]
        a(f"abime/{base}/{i}", f"d.{ext}",
          lambda i=i, b=base: abime(random.Random(GRAINE * 100_000 + i), _base(b, dossier)))
    return cas


def _parties(n, contenu):
    return [(f"word/header{i}.xml", contenu) for i in range(n)]


def _imbrique(prof):
    z = docx(par(PHRASE))
    for _ in range(prof):
        z = zip_([("word/document.xml", z)])
    return z


def _enchaine(octets, k):
    for _ in range(k):
        octets = zlib.compress(octets, 9)
    return octets


def _formulaire(suivant):
    return (
        "<< /Type /XObject /Subtype /Form /BBox [0 0 9 9] /Length 5 "
        f"/Resources << /XObject << /X {suivant} 0 R >> >> >>\n"
        "stream\n/X Do\nendstream").encode()


def _base(nom, dossier):
    if nom == "genere.docx":
        return docx(par(PHRASE) * 50)
    if nom == "genere.odt":
        return odt(f"<text:p>{PHRASE}</text:p>" * 50)
    with open(os.path.join(dossier, nom), "rb") as f:
        return f.read()


# --- Serveur et mesure -----------------------------------------------------


class Demo:
    """Le vrai `bin/serve.dart`, en mode répétition (aucun appel réseau)."""

    def __init__(self):
        env = {k: v for k, v in os.environ.items() if not k.endswith("_API_KEY")}
        env.update(PORT=str(PORT), ECLUSE_DEMO_REPETITION="1")
        self.journal = tempfile.TemporaryFile()
        self.p = subprocess.Popen(
            ["dart", "run", "bin/serve.dart"], cwd=DEMO, env=env,
            stdout=self.journal, stderr=self.journal, start_new_session=True)
        for _ in range(600):
            try:
                socket.create_connection(("127.0.0.1", PORT), 1).close()
                break
            except OSError:
                time.sleep(0.1)
        else:
            raise SystemExit("La démo n'a pas démarré.")
        self.pid = self._pid_serveur()

    def _pid_serveur(self):
        """Processus du groupe qui occupe le plus de mémoire : la VM du serveur."""
        groupe = []
        for d in filter(str.isdigit, os.listdir("/proc")):
            try:
                if os.getpgid(int(d)) == self.p.pid:
                    groupe.append((self._memoire("VmRSS", int(d)), int(d)))
            except (OSError, AttributeError):
                pass
        return max(groupe)[1]

    def _memoire(self, champ, pid=None):
        with open(f"/proc/{pid or self.pid}/status") as f:
            return int(re.search(champ + r":\s+(\d+)", f.read())[1]) / 1024

    def vivant(self):
        return os.path.exists(f"/proc/{self.pid}") and self.p.poll() is None

    def arrete(self):
        try:
            os.killpg(self.p.pid, signal.SIGKILL)
        except ProcessLookupError:
            pass
        self.p.wait()
        time.sleep(0.3)

    def depose(self, nom, octets):
        corps = json.dumps(
            {"filename": nom, "bytes": base64.b64encode(octets).decode()}).encode()
        with open(f"/proc/{self.pid}/clear_refs", "w") as f:
            f.write("5")
        avant = self._memoire("VmRSS")
        c = http.client.HTTPConnection("127.0.0.1", PORT, timeout=DELAI_S)
        t = time.monotonic()
        try:
            c.request("POST", "/api/ingest", corps, {"content-type": "application/json"})
            r = c.getresponse()
            code, rep = r.status, r.read()
        except socket.timeout:
            code, rep = "délai", b""
        except OSError as e:
            code, rep = type(e).__name__, b""
        duree = time.monotonic() - t
        c.close()
        pic = self._memoire("VmHWM") if self.vivant() else None
        try:
            j = json.loads(rep)
        except ValueError:
            j = {}
        if "text" in j:
            verdict, detail = "lu", f"{len(j['text'])} caractères"
        elif "error" in j:
            verdict, detail = "refusé", j["error"]
        else:
            verdict, detail = "SANS MOTIF", str(code)
        return dict(code=code, verdict=verdict, detail=detail, depot=len(octets),
                    duree=round(duree, 3), avant=round(avant), vivant=self.vivant(),
                    pic=None if pic is None else round(pic),
                    hausse=None if pic is None else round(pic - avant))


def hors_seuil(r):
    return (not r["vivant"] or r["duree"] > SEUIL_S
            or r["hausse"] is None or r["hausse"] > SEUIL_MIO)


def mesurer(sortie, filtre):
    demo = None
    with open(sortie, "w", encoding="utf-8") as f:
        for nom, fichier, fabrique in familles():
            if filtre and not re.search(filtre, nom):
                continue
            octets = fabrique()
            # Un tas déjà agrandi par un dépôt précédent cacherait la hausse
            # du suivant : on repart d'un serveur neuf.
            if demo and demo._memoire("VmRSS") > demo.repos + MARGE_MIO:
                demo.arrete()
                demo = None
            if demo is None:
                demo = Demo()
                demo.depose("chauffe.txt", PHRASE.encode())
                demo.repos = demo._memoire("VmRSS")
            r = {"cas": nom, **demo.depose(fichier, octets)}
            if hors_seuil(r):
                demo.arrete()
                demo = None
            f.write(json.dumps(r, ensure_ascii=False) + "\n")
            f.flush()
    if demo:
        demo.arrete()


def main(args):
    if args[:1] == ["liste"]:
        noms = [c[0] for c in familles()]
        print("\n".join(noms))
        print(len(noms), "cas", file=sys.stderr)
    elif args[:1] == ["mesurer"] and len(args) in (2, 3):
        mesurer(args[1], args[2] if len(args) == 3 else None)
    elif args[:1] == ["ecrire"] and len(args) == 3:
        for nom, fichier, fabrique in familles():
            if nom == args[1]:
                chemin = os.path.join(args[2], fichier)
                with open(chemin, "wb") as f:
                    f.write(fabrique())
                print(chemin)
                return 0
        print("Cas inconnu (voir « liste »).", file=sys.stderr)
        return 2
    else:
        print(__doc__)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
