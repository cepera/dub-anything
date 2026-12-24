"""Russian and English as sources for Polish: their letters survive normalization."""

import pathlib
import sys
import unittest

sys.path.insert(1, str(pathlib.Path(__file__).resolve().parents[2] / "scripts"))
from dubbing.languages import ISO3, LANGUAGES, OTHERS, PAIRS, pl, ru


class RegistryTests(unittest.TestCase):
    def test_the_pair_and_its_languages_are_known(self):
        self.assertIn(("ru", "pl"), PAIRS)
        self.assertIn(("en", "pl"), PAIRS)
        self.assertNotIn("ru", OTHERS)
        self.assertEqual((ISO3["ru"], ISO3["pl"]), ("rus", "pol"))
        self.assertEqual(LANGUAGES["pl"].OCR[0], "LATIN")


class RussianTests(unittest.TestCase):
    def test_units_keep_cyrillic_and_short_i_but_fold_yo(self):
        self.assertEqual(ru.units("Ёлки, я пойду! Йогурт 25"), ["елки", "я", "пойду", "йогурт", "25"])

    def test_qa_reads_numbers_and_catches_changed_meaning(self):
        self.assertEqual(ru.compare("Мне двадцать пять лет.", "Мне 25 лет.")[0], [])
        self.assertIn("negation differs", ru.compare("Я не пойду туда.", "Я пойду туда.")[0])
        notes = ru.compare("Купи два молока.", "Купи три молока.")[0]
        self.assertTrue(any(n.startswith("number differs") for n in notes))


class PolishTests(unittest.TestCase):
    def test_units_fold_diacritics_including_l_with_stroke(self):
        self.assertEqual(pl.units("Żółw łapie ćmę"), ["zolw", "lapie", "cme"])
        self.assertEqual(pl.compare("Żółw łapie ćmę.", "zolw lapie cme")[0], [])

    def test_qa_reads_numbers_and_catches_changed_meaning(self):
        self.assertEqual(pl.compare("Mam dwadzieścia pięć lat.", "Mam 25 lat.")[0], [])
        self.assertIn("negation differs", pl.compare("Nie idę tam.", "Idę tam.")[0])
        notes = pl.compare("Kup dwa mleka.", "Kup trzy mleka.")[0]
        self.assertTrue(any(n.startswith("number differs") for n in notes))

    def test_grouped_thousands_reach_the_engine_as_one_number(self):
        self.assertEqual(pl.speakable("To kosztuje 150 000 zł, a nie 2.500."), "To kosztuje 150000 zł, a nie 2500.")


if __name__ == "__main__":
    unittest.main()
