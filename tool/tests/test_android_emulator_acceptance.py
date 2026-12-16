"""Synthetic accessibility fixtures test the oracle, never the Android runtime."""
from pathlib import Path
import sys
import unittest
import xml.etree.ElementTree as ET

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from android_emulator_acceptance import classify


class EmulatorOracleTest(unittest.TestCase):
    copy = dict(exploreTagline="Explore now", filterAllAnime="All anime",
                filterAllDifficulty="All levels", errorTitle="Error",
                retry="Retry", emptyCatalogTitle="Kitchen ready",
                noResultsTitle="No recipes found")
    catalog = {"en": (copy, "Example dish", "Only on this dish's detail")}

    def state(self, *labels, package="app", visible="true"):
        root = ET.Element("hierarchy")
        for text in labels:
            ET.SubElement(root, "node", {"package": package, "content-desc": text,
                                        "visible-to-user": visible, "bounds": "[20,10][80,30]"})
        return classify(ET.tostring(root), "app", self.catalog)

    def test_merged_flutter_card_selects_visible_bounds(self):
        self.assertEqual(self.state("Explore now", "01\nExample dish\n15 min"),
                         ("CATALOG", "en", (50, 20)))

    def test_only_exact_detail_content_advances(self):
        self.assertEqual(self.state("Example dish")[0], "TITLE_ONLY")
        self.assertEqual(self.state("Example dish", "Wrong text")[0], "TITLE_ONLY")
        self.assertEqual(self.state("Wrong title", "Only on this dish's detail")[0], "OTHER")
        self.assertEqual(self.state("Example dish", "Only on this dish's detail")[0], "DETAIL")

    def test_tab_header_and_splash_are_not_catalog(self):
        self.assertEqual(self.state("Recipes")[0], "OTHER")
        self.assertEqual(self.state("Explore now")[0], "EXPLORE")
        self.assertEqual(self.state("All anime", "All levels")[0], "EXPLORE")
        self.assertEqual(self.state()[0], "NO_APP_LABELS")

    def test_error_or_onboarding_wins_over_underlying_card(self):
        for label in ("Error", "Retry", "Kitchen ready", "No recipes found"):
            self.assertEqual(self.state("Explore now", "Example dish", label)[0],
                             "ERROR_OR_EMPTY")
        self.assertEqual(self.state("Explore now", "Example dish", "Get started")[0],
                         "ONBOARDING")

    def test_hidden_and_other_packages_are_not_accepted(self):
        self.assertEqual(self.state("Explore now", "Example dish", visible="false")[0],
                         "NO_APP_LABELS")
        self.assertEqual(self.state("Explore now", "Example dish", package="other")[0],
                         "NO_APP_LABELS")

    def test_missing_dump_is_not_success(self):
        with self.assertRaises(ET.ParseError):
            classify(b"", "app", self.catalog)
