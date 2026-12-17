"""Fail-closed checks for the Cooking-specific C04 witness admission."""
from copy import deepcopy
from hashlib import sha256
import json
from pathlib import Path
from shutil import copyfile
import sys
from tempfile import TemporaryDirectory
import unittest

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tool"))
from final49_successors import (ContractError, HISTORIC, P0_KEYS, REVISION_PATH,
                                WAVE_PATH, _parse_revision, _unique_object,
                                load_final49)


class Final49SuccessorTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.contract = load_final49(ROOT)
        cls.ledger = json.loads((ROOT / REVISION_PATH).read_bytes())

    def sandbox(self):
        temp = TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        root = Path(temp.name)
        for path in [*(f"tool/final49/{file}" for file in HISTORIC), WAVE_PATH, REVISION_PATH]:
            target = root / path
            target.parent.mkdir(parents=True, exist_ok=True)
            copyfile(ROOT / path, target)
        return root

    def test_exact_v1_and_v2_have_the_same_checked_field_set(self):
        contract = self.contract
        self.assertEqual(len(contract.historical), 474)
        self.assertEqual(len(contract.successors), 35)
        self.assertEqual(len(contract.minimum_versions), 14)
        self.assertLessEqual(P0_KEYS, contract.successors.keys())
        self.assertEqual(
            sum(contract.expected(*key) == v1 for key, (_, v1) in contract.historical.items()), 439)
        self.assertTrue(all(k in contract.historical for k in contract.successors))

    def test_edited_historical_input_and_historic_scope_fail_at_the_separate_pins(self):
        for path in [*(f"tool/final49/{name}" for name in HISTORIC), WAVE_PATH]:
            with self.subTest(path=path):
                root = self.sandbox()
                f = root / path
                f.write_bytes(f.read_bytes() + b"\n")
                with self.assertRaisesRegex(ContractError, "byte pin mismatch"):
                    load_final49(root)

    def test_missing_ledger_does_not_fall_back_to_v1(self):
        root = self.sandbox()
        (root / REVISION_PATH).unlink()
        with self.assertRaises(FileNotFoundError):
            load_final49(root)

    def test_coherently_rehashed_new_text_is_not_approval(self):
        root = self.sandbox()
        mutated = deepcopy(self.ledger)
        row = mutated["corrections"][0]
        row["after"] = "Unreviewed replacement."
        row["afterSha256"] = sha256(row["after"].encode()).hexdigest()
        (root / REVISION_PATH).write_text(json.dumps(mutated, ensure_ascii=False))
        with self.assertRaisesRegex(ContractError, "byte pin mismatch"):
            load_final49(root)

    def test_unknown_and_duplicate_exact_field_fail_schema_checks(self):
        for change in (None, "steps/unreviewed"):
            with self.subTest(change=change):
                mutated = deepcopy(self.ledger)
                rows = mutated["corrections"]
                if change is None:
                    rows[1] = deepcopy(rows[0])
                else:
                    rows[1]["field"] = change
                with self.assertRaisesRegex(ContractError, "Unexpected Final49 field"):
                    _parse_revision(mutated, self.contract.historical)

    def test_stale_source_version_and_bad_predecessor_fail(self):
        for recipe, earliest in self.contract.minimum_versions.items():
            with self.subTest(recipe=recipe):
                with self.assertRaisesRegex(ContractError, "Stale source version"):
                    self.contract.require_current_version(recipe, earliest - 1)
                self.contract.require_current_version(recipe, earliest)
        for field in ("sourceCommit", "sourceTree"):
            mutated = deepcopy(self.ledger)
            mutated[field] = "0" * 40
            with self.assertRaisesRegex(ContractError, "predecessor tree"):
                _parse_revision(mutated, self.contract.historical)

    def test_wrong_predecessor_text_and_a_wrong_new_hash_are_both_rejected(self):
        for field in ("before", "beforeSha256", "afterSha256"):
            mutated = deepcopy(self.ledger)
            mutated["corrections"][0][field] = "0" * 64
            with self.subTest(field=field), self.assertRaises(ContractError):
                _parse_revision(mutated, self.contract.historical)

    def test_json_duplicate_keys_are_not_last_writer_wins(self):
        with self.assertRaisesRegex(ContractError, "Duplicate JSON key"):
            json.loads('{"authority":"approved","authority":"not approved"}',
                       object_pairs_hook=_unique_object)

    def test_P0s_put_measured_or_labelled_egg_safety_before_serving(self):
        c = self.contract
        katsudon = {
            "de": ("mit einem Küchenthermometer mindestens 71,1 °C", "nur pasteurisierte Eier", "ohne Garen"),
            "es": ("al menos 71,1 °C en el centro con un termómetro", "solo huevo pasteurizado", "sin cocción"),
        }
        ramen = {
            "es": ("pollo ya completamente cocinado", "clara y yema firmes", "solo un huevo pasteurizado etiquetado como apto sin cocción"),
            "pt": ("frango já completamente cozinhado", "clara e gema firmes", "apenas um ovo pasteurizado indicado para utilização sem cozedura"),
        }
        for locale, (measure, pasteurized, suitable) in katsudon.items():
            text = c.expected("recipe_000093", locale, "steps/step_5")
            self.assertIn("60–90", text)
            self.assertLess(text.index(measure), text.index(pasteurized))
            self.assertLess(text.index(pasteurized), text.index(suitable))
        for locale, (poultry, firm, pasteurized) in ramen.items():
            text = c.expected("recipe_000095", locale, "steps/step_1")
            self.assertLess(text.index(poultry), text.index(firm))
            self.assertLess(text.index(firm), text.index(pasteurized))


if __name__ == "__main__":
    unittest.main()
