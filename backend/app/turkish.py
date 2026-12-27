"""Turkish medicines: barcode, brand and Turkish ingredient lookups.

The tables come from the TİTCK list (scripts/download_titck.py, scripts/build_db.py):
    lookup_barcode("8699536090115")  -> the product, its ingredients and their English names
    drugs_of_brand("Parol")          -> ["acetaminophen"]
    english_name("majezik")          -> "flurbiprofen"   (brand or Turkish ingredient name)
    english_name("varfarin")         -> "warfarin"

If the database was built without the TİTCK list, every lookup simply finds nothing.
"""

import re
from contextlib import closing
from functools import lru_cache

from app import sider

_TO_ASCII = str.maketrans({"ş": "s", "ç": "c", "ğ": "g", "ı": "i", "ö": "o", "ü": "u",
                           "â": "a", "î": "i", "û": "u"})


def fold(text):
    """Lower case without Turkish letters: "MAJEZİK", "Majezik", "majezık" -> "majezik"
    (same as scripts/titck.py)."""
    text = (text or "").replace("İ", "i").replace("I", "ı").lower()
    return " ".join(text.translate(_TO_ASCII).split())


def _has_tables(con):
    return con.execute(
        "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = 'tr_products'").fetchone() is not None


@lru_cache
def _tables(db_path):
    """(brands, turkish ingredients, ATC codes) read once:
        brands      {"parol": ("acetaminophen",)}
        ingredients {"parasetamol": "acetaminophen"}
        atc         {"acetaminophen": {"N02BE01"}}  (from single-ingredient products)
    """
    brands, ingredients, atc = {}, {}, {}
    with closing(sider._connect(db_path)) as con:
        if not _has_tables(con):
            return {}, {}, {}
        rows = con.execute(
            "SELECT p.barcode, p.brand, p.atc, d.turkish, d.drug "
            "FROM tr_products AS p JOIN tr_product_drugs AS d USING (barcode)").fetchall()
    per_product = {}
    for barcode, brand, code, turkish, drug in rows:
        per_product.setdefault(barcode, (brand, code, []))[2].append((turkish, drug))
    for brand, code, parts in per_product.values():
        if brand:
            brands.setdefault(brand, set()).update(d for _t, d in parts if d)
        for turkish, drug in parts:
            if drug:
                ingredients.setdefault(fold(turkish), drug)
        if len(parts) == 1 and parts[0][1] and code:
            atc.setdefault(parts[0][1], set()).add(code)
    # every ingredient of every product of the brand ("augmentin" -> amoxicillin, clavulanate)
    brands = {b: tuple(sorted(v)) for b, v in brands.items() if v}
    return brands, ingredients, atc


def _db():
    return str(sider.DB_PATH)


def normalize_barcode(code):
    """"08699536090115" (GTIN-14) or "8699536090115" -> "8699536090115"; None if not a barcode."""
    digits = re.sub(r"\s", "", code or "")
    if not re.fullmatch(r"\d{8,14}", digits):
        return None
    if len(digits) == 14 and digits.startswith("0"):
        digits = digits[1:]
    return digits


def lookup_barcode(code):
    """The product with this barcode, or None.

    {"barcode": "8699536090115", "product": "PAROL 500 MG TABLET, 20 TABLET",
     "brand": "parol", "atc": "N02BE01", "ingredients_turkish": "parasetamol",
     "ingredients": [{"turkish": "parasetamol", "drug": "acetaminophen",
                      "in_side_effect_database": true}]}
    """
    barcode = normalize_barcode(code)
    if barcode is None:
        return None
    with closing(sider._connect()) as con:
        if not _has_tables(con):
            return None
        product = con.execute(
            "SELECT barcode, name, brand, ingredients, atc FROM tr_products WHERE barcode = ?",
            (barcode,)).fetchone()
        if product is None:
            return None
        parts = con.execute(
            "SELECT turkish, drug FROM tr_product_drugs WHERE barcode = ? ORDER BY rowid", (barcode,)).fetchall()
    names = set(sider.get_drug_names())
    return {
        "barcode": product[0],
        "product": product[1],
        "brand": product[2],
        "atc": product[4] or None,
        "ingredients_turkish": product[3],
        "ingredients": [
            {"turkish": turkish, "drug": drug, "in_side_effect_database": drug in names}
            for turkish, drug in parts
        ],
    }


def drugs_of_brand(name):
    """English ingredient names of a Turkish brand: "Parol" -> ["acetaminophen"]; [] if unknown."""
    return list(_tables(_db())[0].get(fold(name), ()))


def english_name(name):
    """English drug name for a Turkish brand with one ingredient or a Turkish
    ingredient name: "Majezik" -> "flurbiprofen", "varfarin" -> "warfarin". None if unknown."""
    brands, ingredients, _atc = _tables(_db())
    key = fold(name)
    drugs = brands.get(key, ())
    if len(drugs) == 1:
        return drugs[0]
    return ingredients.get(key)


def turkish_ingredients(name):
    """Turkish ingredient texts of every product of a brand, as in the TİTCK list:
    "Augmentin BID" -> ["amoksisilin trihidrat, potasyum klavulanat"]; [] if unknown."""
    with closing(sider._connect()) as con:
        if not _has_tables(con):
            return []
        rows = con.execute("SELECT DISTINCT ingredients FROM tr_products WHERE brand = ?", (fold(name),)).fetchall()
    return [r[0] for r in rows if r[0]]


def brand_names():
    """{brand: English drug name} for brands with one ingredient (for the search box)."""
    return {b: d[0] for b, d in _tables(_db())[0].items() if len(d) == 1}


def atc_codes(drug):
    """ATC codes of an English drug name, from the Turkish list: "ibuprofen" -> {"M01AE01", ...}."""
    return set(_tables(_db())[2].get(drug, ()))
