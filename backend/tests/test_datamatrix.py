"""Reading the square code (GS1 DataMatrix) on medicine boxes: app/datamatrix.py"""

from datetime import date

import pytest

from app.datamatrix import GS, NotADataMatrix, parse_datamatrix

TODAY = date(2026, 12, 18)


def test_code_with_brackets():
    code = parse_datamatrix("(01)08699536090115(21)ABC123(17)280131(10)LOT42", today=TODAY)
    assert code["gtin"] == "08699536090115"
    assert code["barcode"] == "8699536090115"
    assert (code["serial"], code["batch"], code["expiry"]) == ("ABC123", "LOT42", "2028-01-31")
    assert code["expired"] is False


def test_code_from_a_scanner_with_separators():
    raw = "]d2" + "0108699536090115" + "21ABC123" + GS + "17280131" + "10LOT42"
    assert parse_datamatrix(raw, today=TODAY)["serial"] == "ABC123"
    assert parse_datamatrix(raw, today=TODAY)["batch"] == "LOT42"


def test_code_without_separators():
    code = parse_datamatrix("010869953609011521ABC12317280131" + "10LOT42", today=TODAY)
    assert (code["serial"], code["expiry"], code["batch"]) == ("ABC123", "2028-01-31", "LOT42")


def test_day_00_means_end_of_month():
    assert parse_datamatrix("(01)08699536090115(17)280200", today=TODAY)["expiry"] == "2028-02-29"


def test_expired_box():
    code = parse_datamatrix("(01)08699536090115(17)261130", today=TODAY)
    assert code["expired"] is True
    assert code["days_to_expiry"] == -18


@pytest.mark.parametrize("raw", ["", "hello", "(21)ABC", "(01)123", "(01)08699536090115(17)281399"])
def test_unreadable_codes(raw):
    with pytest.raises(NotADataMatrix):
        parse_datamatrix(raw, today=TODAY)
