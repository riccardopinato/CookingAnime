"""Synthetic accessibility fixtures test the oracle, never the Android runtime."""
import contextlib
import hashlib
import io
import json
from pathlib import Path
import struct
import subprocess
from tempfile import TemporaryDirectory
import sys
import unittest
from unittest.mock import patch
from zipfile import ZipFile
import zlib
import xml.etree.ElementTree as ET

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import android_emulator_acceptance as gate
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

    def test_substring_does_not_count_as_title_or_error(self):
        self.assertEqual(self.state("Example dishes")[0], "OTHER")
        self.assertEqual(self.state("No telemetry error was reported", "Explore now")[0], "EXPLORE")

    def test_node_outside_actual_display_cannot_be_tapped(self):
        root = ET.Element("hierarchy")
        ET.SubElement(root, "node", {"package": "app", "text": "Example dish",
                                    "bounds": "[360,800][480,980]"})
        self.assertEqual(classify(ET.tostring(root), "app", self.catalog, (360, 800))[0],
                         "NO_APP_LABELS")


class EmulatorEntryPointTest(unittest.TestCase):
    """These fakes test exit/result semantics, not an Android execution."""

    def setUp(self):
        temp = TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.out = self.root / "output"
        self.out.mkdir()
        self.apk = self.root / "test-fixture.zip"
        canonical = {
            "assets/catalog/manifest.json": {
                "contentAsset": "assets/catalog/catalog.json",
                "localeAssets": {
                    lang: f"assets/catalog/locales/{lang}.json"
                    for lang in ("de", "en", "es", "fr", "it", "pt")
                },
            },
            "assets/catalog/catalog.json": {"recipes": [{"id": "recipe_000001", "status": "published"}]},
        }
        for lang, path in canonical["assets/catalog/manifest.json"]["localeAssets"].items():
            canonical[path] = {"recipes": {
                "recipe_000001": {
                    "title": f"Example dish {lang}", "description": f"Specific description {lang}",
                },
            }}
            translation = self.root / f"lib/l10n/app_{lang}.arb"
            translation.parent.mkdir(parents=True, exist_ok=True)
            translation.write_text(json.dumps({k: f"{v} {lang}" for k, v in EmulatorOracleTest.copy.items()}))
        with ZipFile(self.apk, "w") as archive:
            archive.writestr("lib/x86_64/libflutter.so", b"synthetic path sentinel, not a Flutter binary")
            for rel, value in canonical.items():
                target = self.root / rel
                target.parent.mkdir(parents=True, exist_ok=True)
                payload = json.dumps(value).encode()
                target.write_bytes(payload)
                archive.writestr("assets/flutter_assets/" + rel, payload)
        self.pkg = gate.PACKAGE

    def labels(self, *labels):
        root = ET.Element("hierarchy")
        for text in labels:
            ET.SubElement(root, "node", {"package": self.pkg, "content-desc": text,
                                        "visible-to-user": "true", "bounds": "[20,10][80,30]"})
        return ET.tostring(root)

    @staticmethod
    def screenshot():
        def chunk(name, data):
            return struct.pack(">I", len(data)) + name + data + struct.pack(">I", zlib.crc32(name + data))

        return (gate.PNG_HEADER
                + chunk(b"IHDR", struct.pack(">IIBBBBB", 360, 800, 8, 2, 0, 0, 0))
                + chunk(b"IDAT", zlib.compress(bytes(800 * (1 + 360 * 3))))
                + chunk(b"IEND", b""))

    def execute(self, mode="valid", serial="emulator-5554"):
        state = {"pid": 0, "detail": False, "now": 0, "calls": []}

        def runner(args, **kw):
            cmd = args[3:]
            state["calls"].append(cmd)
            result_code = 0
            error = b""
            result = b""
            if cmd[:2] == ["shell", "getprop"]:
                result = b"35" if cmd[-1] == "ro.build.version.sdk" else (
                    b"0" if mode == "not_emulator" else b"1"
                )
            elif cmd[:2] == ["shell", "wm"]:
                result = b"Physical size: 360x800\n"
            elif cmd[:3] == ["shell", "am", "start"]:
                state["pid"] += 1
                state["detail"] = False
            elif cmd[:3] == ["shell", "am", "force-stop"]:
                state["detail"] = None
            elif cmd[:2] == ["shell", "pidof"]:
                if state["detail"] is None:
                    result_code = 1
                else:
                    result = str(1000 + state["pid"]).encode()
            elif cmd[:3] == ["shell", "uiautomator", "dump"]:
                if mode == "missing_dump":
                    error = b"ERROR: null root node returned by UiTestAutomationBridge."
                else:
                    result = f"UI hierchary dumped to: {cmd[-1]}\n".encode()
            elif cmd[:2] == ["exec-out", "cat"]:
                if mode == "missing_dump":
                    self.fail("A failed dump must never reuse a stale XML file")
                if state["detail"]:
                    desc = "Wrong detail" if mode == "wrong_detail" else "Specific description en"
                    result = self.labels("Example dish en", desc)
                else:
                    result = self.labels("Explore now en", "01\nExample dish en\n15 min")
            elif cmd[:2] == ["exec-out", "screencap"]:
                result = self.screenshot()
            elif cmd[:3] == ["shell", "input", "tap"]:
                state["detail"] = True
            elif cmd[:2] == ["shell", "dumpsys"]:
                result = f"Splash Screen {self.pkg}".encode()
            elif cmd[:1] != ["install"]:
                raise AssertionError(f"Unexpected adb command: {cmd}")
            return subprocess.CompletedProcess(args, result_code, result, error)

        with patch.object(gate, "ROOT", self.root), contextlib.redirect_stdout(io.StringIO()):
            gate.smoke(serial, self.pkg, self.apk, self.out, run=runner,
                       clock=lambda: state["now"], sleep=lambda n: state.update(now=state["now"] + n),
                       view_timeout=3)
        return state

    def test_navigation_oracle_requires_two_distinct_processes(self):
        state = self.execute()
        proof = json.loads((self.out / "navigation.json").read_text())
        self.assertEqual(proof["display"], [360, 800])
        self.assertEqual([x["pid"] for x in proof["episodes"]], [1001, 1002])
        self.assertTrue(all(x["locale"] == "en" for x in proof["episodes"]))
        self.assertEqual(len([c for c in state["calls"] if c[:3] == ["shell", "input", "tap"]]), 2)
        self.assertEqual(len(proof["evidenceSha256"]), 8)
        for file, digest in proof["evidenceSha256"].items():
            self.assertEqual(hashlib.sha256((self.out / file).read_bytes()).hexdigest(), digest)

    def test_splash_and_pid_alive_without_ui_xml_fail_closed(self):
        with self.assertRaisesRegex(TimeoutError, "visible content missing.*SPLASH"):
            self.execute("missing_dump")
        self.assertFalse((self.out / "navigation.json").exists())
        self.assertTrue((self.out / "launch-timeout.png").exists())

    def test_wrong_recipe_detail_does_not_complete(self):
        with self.assertRaisesRegex(TimeoutError, "launch-detail: required visible content missing"):
            self.execute("wrong_detail")
        self.assertFalse((self.out / "navigation.json").exists())

    def test_emulator_identity_is_checked_twice(self):
        with self.assertRaisesRegex(ValueError, "only the Cooking Anime emulator"):
            self.execute(serial="real_device")
        with self.assertRaisesRegex(ValueError, "identify itself as an emulator"):
            self.execute("not_emulator")

    def test_mismatch_between_candidate_apk_and_source_is_rejected(self):
        (self.root / "assets/catalog/locales/en.json").write_text("{}")
        with self.assertRaisesRegex(ValueError, "Stale packaged catalog"):
            self.execute()

    def test_short_png_is_not_visual_evidence(self):
        with self.assertRaisesRegex(ValueError, "incomplete emulator PNG"):
            gate.png_size(self.screenshot()[:-12])


class EmulatorSdkBoundaryTest(unittest.TestCase):
    """Test the scaffold, not Gradle's merged manifest or real Play/UMP behavior."""
    workflow = "riccardopinato/CookingAnime/.github/workflows/android-emulator-acceptance.yml"
    android = "{http://schemas.android.com/apk/res/android}"
    tools = "{http://schemas.android.com/tools}"
    blocked = {"com.android.vending.BILLING", "com.google.android.gms.permission.AD_ID"}

    def setUp(self):
        import plistlib
        self.sandbox = TemporaryDirectory()
        self.addCleanup(self.sandbox.cleanup)
        self.root = Path(self.sandbox.name)
        main = self.root / "android/app/src/main/AndroidManifest.xml"
        main.parent.mkdir(parents=True)
        main.write_text('<manifest><application/></manifest>')
        self.debug = self.root / "android/app/src/debug/AndroidManifest.xml"
        self.debug.parent.mkdir(parents=True)
        self.initial = ('<manifest xmlns:android="http://schemas.android.com/apk/res/android">'
                        '<uses-permission android:name="android.permission.INTERNET"/></manifest>')
        self.debug.write_text(self.initial)
        ios = self.root / "ios/Runner/Info.plist"
        ios.parent.mkdir(parents=True)
        ios.write_bytes(plistlib.dumps({"CFBundleName": "x"}))

    def bootstrap(self, *, enabled=True, workflow=None):
        import os
        import runpy
        config = Path(__file__).resolve().parents[1] / "configure_ads_qa.py"
        env = {"GITHUB_WORKFLOW_REF": (workflow or self.workflow) + "@refs/pull/107/merge"}
        if enabled:
            env["COOKING_EMULATOR_OFFLINE"] = "1"
        old = Path.cwd()
        try:
            os.chdir(self.root)
            with patch.dict(os.environ, env, clear=True):
                runpy.run_path(str(config), run_name="__main__")
        finally:
            os.chdir(old)

    def test_only_emulator_debug_removes_inherited_permissions(self):
        self.bootstrap()
        self.bootstrap()
        nodes = ET.parse(self.debug).findall("uses-permission")
        self.assertCountEqual([n.get(self.android + "name") for n in nodes
                               if n.get(self.tools + "node") == "remove"], self.blocked)
        self.assertEqual([n.get(self.android + "name") for n in nodes
                          if not n.get(self.tools + "node")], ["android.permission.INTERNET"])
        main = ET.parse(self.root / "android/app/src/main/AndroidManifest.xml")
        self.assertFalse(main.findall("uses-permission"))
        self.assertEqual(len(main.findall("application/meta-data")), 2)

    def test_combined_qa_keeps_the_unmodified_debug_manifest(self):
        self.bootstrap(enabled=False, workflow="riccardopinato/CookingAnime/.github/workflows/billing-sandbox-proof.yml")
        self.assertEqual(self.debug.read_text(), self.initial)

    def test_other_workflow_cannot_accidentally_enable_emulator_overlay(self):
        with self.assertRaisesRegex(ValueError, "emulator workflow"):
            self.bootstrap(workflow=self.workflow + ".untrusted")
        self.assertEqual(self.debug.read_text(), self.initial)

    def test_explicit_debug_permission_is_never_silently_removed(self):
        self.debug.write_text(self.initial.replace("android.permission.INTERNET", "com.android.vending.BILLING"))
        before = self.debug.read_bytes()
        with self.assertRaisesRegex(ValueError, "explicit permission"):
            self.bootstrap()
        self.assertEqual(self.debug.read_bytes(), before)
