"""Turkish medicines: building the tables (scripts/titck.py) and the lookups (app/turkish.py, API)."""

import pytest
from fastapi.testclient import TestClient

from app.main import app
from app.sider import find_drug
from app.turkish import drugs_of_brand, english_name, fold, lookup_barcode, normalize_barcode
from scripts.build_db import backend_name_finder
from scripts.titck import IngredientMapper, brand_of, clean_ingredient, split_ingredients

client = TestClient(app)


# ---------- building: scripts/titck.py ----------

@pytest.mark.parametrize("product, brand", [
    ("PAROL 500 MG TABLET, 20 TABLET", "parol"),
    ("MAJEZIK % 0.25 GARGARA, 200 ML", "majezik"),          # plain capital I
    ("AUGMENTIN BID 1000 MG FILM KAPLI TABLET", "augmentin bid"),
    ("% 0,4 LIDODEKS %5 DEKSTROZ İÇİNDE", "lidodeks"),       # leading strength skipped
    ("NEXIUM 20 MG ENTERIK KAPLI PELLET TABLET", "nexium"),
])
def test_brand_of(product, brand):
    assert brand_of(product) == brand


def test_fold_ignores_turkish_letters_and_case():
    assert fold("MAJEZİK") == fold("Majezik") == fold("majezık") == "majezik"


def test_salt_words_are_removed():
    assert clean_ingredient("levofloksasin hemihidrat") == "levofloksasin"
    assert clean_ingredient("Kolekalsiferol (Vitamin D3)") == "kolekalsiferol"
    assert split_ingredients("amoksisilin trihidrat, potasyum klavulanat") == ["amoksisilin", "klavulanat"]


ATC = {"B01AA03": ["warfarin"], "N02BB02": ["metamizole sodium"], "N06BX03": ["piracetam"],
       "N05AH04": ["quetiapine"], "J01CR02": ["amoxicillin", "clavulanate"]}
DB_NAMES = {"warfarin", "metamizole", "quetiapine", "amoxicillin", "aspirin", "metaraminol", "acetaminophen"}


@pytest.fixture
def mapper():
    return IngredientMapper(ATC, DB_NAMES, backend_name_finder(DB_NAMES))


def test_one_ingredient_atc_code_gives_the_english_name(mapper):
    assert mapper.map("varfarin", "B01AA03", True) == ("warfarin", "atc")
    assert mapper.map("ketiapin", "N05AH04", True) == ("quetiapine", "atc")


def test_atc_code_beats_look_alike_names(mapper):
    # "pirasetam" looks like acetaminophen and "metamizol" like metaraminol; the ATC code knows better
    assert mapper.map("pirasetam", "N06BX03", True) == ("piracetam", "atc")
    assert mapper.map("metamizol", "N02BB02", True)[0] == "metamizole"


def test_combination_picks_the_most_similar_ingredient(mapper):
    assert mapper.map("amoksisilin", "J01CR02", False) == ("amoxicillin", "atc")


def test_unknown_ingredient_is_kept_turkish(mapper):
    assert mapper.map("bilinmeyen bitki", "", True) == (None, "none")


def test_english_salt_is_removed_for_our_name():
    to_backend = backend_name_finder({"metamizole"})
    assert to_backend("metamizole sodium") == "metamizole"
    assert to_backend("salbutamol") == "albuterol"


# ---------- lookups: app/turkish.py ----------

def test_barcode_lookup():
    product = lookup_barcode("8690000000011")
    assert product["product"] == "PAROL 500 MG TABLET, 20 TABLET"
    assert product["ingredients"] == [
        {"turkish": "parasetamol", "drug": "acetaminophen", "in_side_effect_database": True}]


def test_gtin_14_and_spaces_are_accepted():
    assert normalize_barcode("08690000000011") == "8690000000011"
    assert normalize_barcode("869 0000 000011") == "8690000000011"
    assert normalize_barcode("abc") is None


def test_brand_and_turkish_names():
    assert drugs_of_brand("PAROL") == ["acetaminophen"]
    assert drugs_of_brand("Augmentin BID") == ["amoxicillin", "clavulanate"]
    assert english_name("Orfarin") == "warfarin"
    assert english_name("varfarin") == "warfarin"       # Turkish ingredient name
    assert english_name("augmentin bid") is None         # two ingredients: no single name
    assert english_name("unknown") is None


def test_find_drug_accepts_turkish_brands():
    assert find_drug("Parol") == ("acetaminophen", [])
    assert find_drug("CORASPIN") == ("aspirin", [])
    assert find_drug("varfarin") == ("warfarin", [])


# ---------- API ----------

def test_barcode_endpoint():
    response = client.get("/barcode/8690000000073")
    assert response.status_code == 200
    assert response.json()["ingredients"][0]["drug"] == "warfarin"


def test_unknown_barcode_is_404():
    assert client.get("/barcode/8690000009999").status_code == 404


def test_product_without_english_name():
    item = client.get("/barcode/8690000000080").json()["ingredients"][0]
    assert item == {"turkish": "bilinmeyen bitki özü", "drug": None, "in_side_effect_database": False}


def test_scan_datamatrix():
    body = client.post("/scan", json={"code": "(01)08690000000011(21)SN1(17)290600(10)B7"}).json()
    assert body["serial"] == "SN1" and body["batch"] == "B7" and body["expiry"] == "2029-06-30"
    assert body["product"]["brand"] == "parol"


def test_scan_plain_barcode():
    body = client.post("/scan", json={"code": "8690000000042"}).json()
    assert body["serial"] is None
    assert body["product"]["ingredients"][0]["drug"] == "ibuprofen"


def test_scan_unreadable_code_is_400():
    assert client.post("/scan", json={"code": "hello"}).status_code == 400


def test_drug_search_finds_turkish_brands():
    assert client.get("/drugs", params={"search": "paro"}).json() == ["acetaminophen"]
    assert client.get("/drugs", params={"search": "orfa"}).json() == ["warfarin"]


def test_side_effects_by_turkish_brand():
    body = client.get("/drugs/Parol/side-effects").json()
    assert body["drug"] == "acetaminophen"
