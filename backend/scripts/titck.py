"""Turkish medicine list (TİTCK) -> barcodes, brand names and English drug names.

Used by build_db.py. The input files are made by download_titck.py:
    data/titck/ruhsatli_urunler.xlsx   TİTCK "Ruhsatlı Beşeri Tıbbi Ürünler Listesi"
    data/titck/atc_rxnorm.json         ATC code -> English ingredient names (NLM RxClass)

One row of the TİTCK list:
    barcode 8699508010752, "ONADRON 0.75 MG TABLET, 100 TABLET",
    ingredient "dekzametazon" (Turkish), ATC code H02AB02

How a Turkish ingredient name gets its English name
---------------------------------------------------
Turkish names are spelled the Turkish way ("varfarin", "ketiapin", "parasetamol"),
so plain fuzzy matching is not safe: "metamizol" looks more like "metaraminol"
than like "metamizole". We therefore use the ATC code first:

1. "atc":        the product's ATC code (H02AB02) has its English ingredient
                 name in RxClass (dexamethasone). If the code has one
                 ingredient, that is the answer; otherwise the most similar one.
2. "atc-class":  the most similar ingredient of the same ATC class (H02AB),
                 at least CLASS_CUTOFF similar.
3. "name":       a known drug name, at least NAME_CUTOFF similar (strict).
4. no match:     the ingredient is kept in Turkish only.
Before comparing, Turkish spelling is turned into English spelling in a few
ways ("ks" -> "x", "k" -> "c", "f" -> "ph", ...) and the best one counts.
"""

import json
import re
import zipfile
import xml.etree.ElementTree as ET

from rapidfuzz import fuzz, process

ATC_CUTOFF = 80
CLASS_CUTOFF = 85
NAME_CUTOFF = 92

# Salt, water and form words: "levotiroksin sodyum" is levothyroxine.
SALT_WORDS = set("""
sodyum potasyum kalsiyum magnezyum lityum çinko alüminyum disodyum dipotasyum monosodyum
hidroklorür hidroklorur dihidroklorür hcl hci hidrobromür bromür iyodür
fumarat hemifumarat besilat maleat mesilat dimesilat tartarat bitartarat sitrat sülfat sulfat fosfat
asetat süksinat suksinat oksalat laktat glukonat embonat pamoat tosilat dekanoat enantat stearat
palmitat nitrat karbonat bikarbonat hidrojen
monohidrat dihidrat trihidrat tetrahidrat pentahidrat hemihidrat seskihidrat oktahidrat hidrat
anhidr anhidrat anhidröz anhidrus susuz trometamol medoksomil sileksetil aksetil proksetil
dipropiyonat propiyonat valerat asetonid furoat bütirat tuzu baz eşdeğeri olarak mikronize micronized
""".split())

# Names that spelling rules cannot reach
TURKISH_NAMES = {
    "asetilsalisilik asit": "aspirin",
    "asetil salisilik asit": "aspirin",
    "parasetamol": "acetaminophen",
    "metamizol": "metamizole",
    "kolekalsiferol": "cholecalciferol",
    "askorbik asit": "ascorbic acid",
    "folik asit": "folic acid",
    "kafein": "caffeine",
    "salbutamol": "albuterol",
    "klavulanik asit": "clavulanate",
    "klavulanat": "clavulanate",
}

_TO_ASCII = str.maketrans({"ş": "s", "ç": "c", "ğ": "g", "ı": "i", "ö": "o", "ü": "u",
                           "â": "a", "î": "i", "û": "u"})


def tr_lower(text):
    """Lower case the Turkish way: "İ" -> "i", "I" -> "ı"."""
    return (text or "").replace("İ", "i").replace("I", "ı").lower()


def fold(text):
    """Lower case without Turkish letters, for lookups: "MAJEZİK", "Majezik", "majezık" -> "majezik".

    Product names in the list are often typed in plain capitals ("MAJEZIK"), so
    "ı" and "i" cannot be told apart; we compare without them.
    """
    return tr_lower(text).translate(_TO_ASCII)


# Words that end the brand part of a product name: "PAROL 500 MG TABLET" -> "parol"
FORM_WORDS = set(fold(w) for w in """
tablet tablets film kaplı kapli kapsül kapsul sert yumuşak şurup surup süspansiyon suspansiyon
ampul flakon krem jel merhem pomad losyon damla sprey enjeksiyon enjeksiyonluk infüzyon infuzyon
çözelti cozelti toz granül granul efervesan oral i.v. iv im saşe sase fitil ovül ovul inhaler
için icin ağızda dağılan uzatılmış salımlı kontrollü değiştirilmiş gastro dirençli enterik pellet çiğneme
""".split())

_XLSX = "{http://schemas.openxmlformats.org/spreadsheetml/2006/main}"


def read_xlsx(path):
    """Rows of the first sheet as {column letter: text}. Only the standard library is used."""
    with zipfile.ZipFile(path) as z:
        shared = []
        if "xl/sharedStrings.xml" in z.namelist():
            for si in ET.fromstring(z.read("xl/sharedStrings.xml")).iter(_XLSX + "si"):
                shared.append("".join(t.text or "" for t in si.iter(_XLSX + "t")))
        sheet = ET.fromstring(z.read("xl/worksheets/sheet1.xml"))
    for row in sheet.iter(_XLSX + "row"):
        values = {}
        for cell in row.iter(_XLSX + "c"):
            column = re.match(r"[A-Z]+", cell.get("r")).group()
            v = cell.find(_XLSX + "v")
            if cell.get("t") == "s" and v is not None:
                text = shared[int(v.text)]
            elif cell.get("t") == "inlineStr":
                text = "".join(t.text or "" for t in cell.iter(_XLSX + "t"))
            else:
                text = v.text if v is not None else ""
            values[column] = (text or "").replace("\xa0", " ").strip()
        yield values


def read_products(path):
    """[{"barcode", "name", "ingredients", "atc"}] from the TİTCK list (header rows skipped)."""
    products = []
    for row in read_xlsx(path):
        barcode = row.get("B", "")
        if not re.fullmatch(r"\d{8,14}", barcode):
            continue  # title and header rows
        products.append({
            "barcode": barcode,
            "name": row.get("C", ""),
            "ingredients": row.get("D", ""),
            "atc": row.get("E", "").replace(" ", "").upper(),
        })
    return products


def brand_of(product_name):
    """The brand part of a product name: "PAROL 500 MG TABLET, 20 TABLET" -> "parol".

    Folded (see fold()): "MAJEZIK % 0.25 GARGARA" -> "majezik".
    """
    words = []
    for word in fold(product_name).replace(",", " ").split():
        if re.search(r"\d|%", word) or word.strip(".()") in FORM_WORDS:
            if words:
                break
            continue  # "% 0,4 LIDODEKS ...": skip the leading strength
        words.append(word.strip(".()"))
    return " ".join(w for w in words if w)


def clean_ingredient(part):
    """"levofloksasin hemihidrat (as ...)" -> "levofloksasin"."""
    part = re.sub(r"\(.*?\)", " ", tr_lower(part))
    words = [w for w in re.findall(r"[a-zçğıöşüâîû]+", part) if w not in SALT_WORDS]
    return " ".join(words)


def split_ingredients(text):
    """"parasetamol, kafein" -> ["parasetamol", "kafein"]."""
    parts = re.split(r",|\+|/|;| ve ", tr_lower(text))
    return [p for p in (clean_ingredient(x) for x in parts) if p]


def spellings(turkish):
    """English-looking spellings of a Turkish name: "levofloksasin" -> {"levofloxacin", ...}."""
    base = turkish.translate(_TO_ASCII)
    out = {base, base.replace("ks", "x")}
    out.add(base.replace("ks", "x").replace("k", "c"))
    out.add(re.sub(r"s(?=[eiy])", "c", base.replace("ks", "x").replace("k", "c")))
    for name in list(out):
        out.add(name.replace("f", "ph"))
        out.add(name.replace("iy", "i").replace("y", "i"))
        out.add(re.sub(r"t(?=i)", "th", name))
    return out | {name + "e" for name in out}


def _best(turkish, pool):
    """(most similar name in pool, score 0-100)."""
    best = (None, 0)
    if not pool:
        return best
    pool = list(pool)
    for spelling in spellings(turkish):
        hit = process.extractOne(spelling, pool, scorer=fuzz.ratio)
        if hit and hit[1] > best[1]:
            best = (hit[0], hit[1])
    return best


class IngredientMapper:
    """Turns (Turkish ingredient, ATC code) into an English drug name.

    atc_members: {"N02BE01": ["acetaminophen"], ...}   (from atc_rxnorm.json)
    known_names: names in our database + other names (drug_aliases), for step 3
    to_backend:  function that turns an English name into our database name
    """

    def __init__(self, atc_members, known_names, to_backend):
        self.atc_members = atc_members
        self.known_names = set(known_names)
        self.to_backend = to_backend
        self._classes = {}
        for code, names in atc_members.items():
            self._classes.setdefault(code[:5], set()).update(names)

    def map(self, turkish, atc_code, single):
        """(English name or None, method)."""
        if fold(turkish) in TURKISH_NAMES:
            return self.to_backend(TURKISH_NAMES[fold(turkish)]), "name"
        exact = self.atc_members.get(atc_code, [])
        if single and len(exact) == 1:
            return self.to_backend(exact[0]), "atc"
        name, score = _best(turkish, exact)
        if score >= ATC_CUTOFF:
            return self.to_backend(name), "atc"
        name, score = _best(turkish, self._classes.get(atc_code[:5], ()))
        if score >= CLASS_CUTOFF:
            return self.to_backend(name), "atc-class"
        name, score = _best(turkish, self.known_names)
        if score >= NAME_CUTOFF:
            return self.to_backend(name), "name"
        return None, "none"


def atc_members_from_json(path):
    """{ATC code: [English ingredient names]} from download_titck.py's file.

    A member like "acetaminophen / caffeine" (a combination) is split into its parts.
    """
    raw = json.loads(path.read_text(encoding="utf-8"))
    members = {}
    for code, items in raw.items():
        names = members.setdefault(code, [])
        for item in items:
            for part in item["name"].split(" / "):
                part = part.strip().lower()
                if part and part not in names:
                    names.append(part)
    return members
