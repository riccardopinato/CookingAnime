"""Exact-head Debug Android navigation proof; adapted from CookingAnime #107."""
import hashlib
import json
from pathlib import Path
import re
import struct
import subprocess
import sys
import time
import xml.etree.ElementTree as ET
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[1]
PACKAGE = "com.riccardopinato.animekitchen"
PNG_HEADER = b"\x89PNG\r\n\x1a\n"


def fixture(apk):
    """Use one real published recipe from precisely the bytes being installed."""
    def read(path):
        if not re.fullmatch(r"assets/catalog/(?:locales/)?[a-zA-Z0-9_-]+\.json", path):
            raise ValueError(f"Unexpected catalog asset path: {path!r}")
        data = apk.read("assets/flutter_assets/" + path)
        if data != (ROOT / path).read_bytes():
            raise ValueError(f"Stale packaged catalog: {path}")
        return json.loads(data)

    manifest = read("assets/catalog/manifest.json")
    rows = read(manifest["contentAsset"])["recipes"]
    recipe_id = next(r["id"] for r in rows if r["status"] == "published")
    languages = {}
    if set(manifest["localeAssets"]) != {"de", "en", "es", "fr", "it", "pt"}:
        raise ValueError("The APK must have the complete six-locale catalog")
    for locale, path in manifest["localeAssets"].items():
        copy = json.loads((ROOT / f"lib/l10n/app_{locale}.arb").read_text())
        record = read(path)["recipes"][recipe_id]
        if not record["title"].strip() or not record["description"].strip():
            raise ValueError(f"Missing detail oracle: {recipe_id}/{locale}")
        languages[locale] = (copy, record["title"], record["description"])
    return recipe_id, languages


def norm(s):
    return " ".join(s.split()).casefold()


def classify(xml, package, languages, display_size=None):
    """Flutter may merge a card's text into a multiline content description."""
    nodes = []
    for node in ET.fromstring(xml).iter("node"):
        if node.get("package") != package or node.get("visible-to-user") == "false":
            continue
        coords = re.findall(r"-?\d+", node.get("bounds", ""))
        if len(coords) != 4:
            continue
        left, top, right, bottom = map(int, coords)
        left, top = max(0, left), max(0, top)
        if display_size is not None:
            right, bottom = min(right, display_size[0]), min(bottom, display_size[1])
        if right <= left or bottom <= top:
            continue
        for key in ("text", "content-desc"):
            segments = {norm(line) for line in node.get(key, "").splitlines()} - {""}
            nodes.extend((label, ((left + right) // 2, (top + bottom) // 2)) for label in sorted(segments))
    labels = {s for s, _ in nodes}
    if not labels:
        return "NO_APP_LABELS", None, None
    if labels & {"get started", "skip", "welcome", "inizia", "salta", "benvenuto"}:
        return "ONBOARDING", None, None
    for copy, _, _ in languages.values():
        for key in ("errorTitle", "emptyCatalogTitle", "noResultsTitle", "retry"):
            if norm(copy[key]) in labels:
                return "ERROR_OR_EMPTY", None, None
    for locale, (copy, title, description) in languages.items():
        def seen(value):
            return norm(value) in labels

        point = next((p for s, p in nodes if norm(title) == s), None)
        if point and seen(description):
            return "DETAIL", locale, None
        # The tab alone ("Recipes"/"Ricette") is not proof of Explore.
        if seen(copy["exploreTagline"]) or (
                seen(copy["filterAllAnime"]) and seen(copy["filterAllDifficulty"])):
            return ("CATALOG" if point else "EXPLORE"), locale, point
        if point:
            return "TITLE_ONLY", locale, point
    return "OTHER", None, None


def png_size(png):
    if (len(png) < 45 or not png.startswith(PNG_HEADER)
            or png[12:16] != b"IHDR" or png[-8:-4] != b"IEND"):
        raise ValueError("Missing or incomplete emulator PNG")
    size = struct.unpack(">II", png[16:24])
    if not all(100 <= dimension <= 8192 for dimension in size):
        raise ValueError(f"Invalid emulator screenshot size: {size}")
    return size


def smoke(serial, package, apk, out, *, run=subprocess.run, clock=time.monotonic,
          sleep=time.sleep, view_timeout=120):
    def adb(*args, timeout=30, check=True):
        return run(["adb", "-s", serial, *args], timeout=timeout,
                   capture_output=True, check=check)

    def shell(*args, **kwargs):
        return adb("shell", *args, **kwargs).stdout.decode(errors="replace").strip()

    def log(**fields):
        line = json.dumps(fields, ensure_ascii=False)
        print(line, flush=True)
        with (out / "events.jsonl").open("a") as f:
            print(line, file=f)

    def capture(name, xml):
        if xml:
            (out / f"{name}.xml").write_bytes(xml)
        png = adb("exec-out", "screencap", "-p").stdout
        if png_size(png) != display_size:
            raise ValueError("Emulator screenshot does not match the recorded display")
        (out / f"{name}.png").write_bytes(png)

    def pid():
        value = shell("pidof", package, check=False)
        if not value.isdigit():
            raise RuntimeError(f"No unique live process: {value!r}")
        return value

    with ZipFile(apk) as archive:
        if "lib/x86_64/libflutter.so" not in archive.namelist():
            raise ValueError("Not the emulator APK")
        recipe_id, languages = fixture(archive)
    if not re.fullmatch(r"emulator-\d+", serial) or package != PACKAGE:
        raise ValueError("This smoke targets only the Cooking Anime emulator job")
    if not any(shell("getprop", key) == "1" for key in ("ro.boot.qemu", "ro.kernel.qemu")):
        raise ValueError("Android did not identify itself as an emulator")
    log(recipe=recipe_id, device=serial, api=shell("getprop", "ro.build.version.sdk"))
    adb("install", str(apk), timeout=180)  # fresh AVD only, never replace user data
    size = re.findall(r"(\d+)x(\d+)", shell("wm", "size"))[-1]
    display_size = w, h = tuple(map(int, size))

    def await_view(name, process, expected_locale=None):
        detail = expected_locale is not None
        started = clock()
        known = None
        scrolled = False
        state = "NO_DUMP"
        xml = b""
        while clock() - started < view_timeout:
            # Never read the last successful dump after a failed or stale dump.
            path = f"/data/local/tmp/cooking-view-{time.monotonic_ns()}.xml"
            xml = b""
            try:
                result = adb("shell", "uiautomator", "dump", path, timeout=18, check=False)
                report = result.stdout + result.stderr
                written = re.search(rb"dumped to:\s*" + re.escape(path.encode()) + rb"(?=\s|$)", report)
                if result.returncode == 0 and written:
                    xml = adb("exec-out", "cat", path, check=False).stdout
                if not xml:
                    msg = (result.stdout + result.stderr).decode(errors="replace").strip()
                    if msg:
                        log(check=name, dump=msg[:300])
                state, locale, point = classify(xml, package, languages, display_size)
            except (ET.ParseError, subprocess.TimeoutExpired):
                xml = b""
                state, locale, point = "NO_DUMP", None, None
            if pid() != process:
                raise RuntimeError("Unexpected process change")
            if state in ("NO_DUMP", "NO_APP_LABELS", "OTHER"):
                windows = shell("dumpsys", "window", "windows")
                if "splash screen " + package in windows.lower():
                    state = "SPLASH"
            log(check=name, elapsed=round(clock() - started, 1),
                state=state, locale=locale, pid=process, point=point)
            if not (out / f"{name}-initial.png").exists():
                capture(name + "-initial", xml)
            if state in ("ERROR_OR_EMPTY", "ONBOARDING"):
                capture(name + "-blocked", xml)
                raise RuntimeError(f"{name} blocked by {state}")
            if detail:
                if state == "DETAIL" and locale == expected_locale:
                    capture(name, xml)
                    return
            else:
                if state in ("CATALOG", "EXPLORE") and not known:
                    known = locale
                    capture(name + "-explore", xml)
                if known and locale == known and state in ("TITLE_ONLY", "CATALOG"):
                    x, y = point
                    if 0 < x < w and 0 < y < h * 0.87:
                        capture(name, xml)
                        shell("input", "tap", str(x), str(y))
                        return locale
                if known and not scrolled and state in ("CATALOG", "EXPLORE"):
                    # Bring the first card above bottom navigation, not a fixed tap.
                    shell("input", "swipe", str(w // 2), str(h * 3 // 4),
                          str(w // 2), str(h // 2), "650")
                    scrolled = True
            sleep(1)
        capture(name + "-timeout", xml)
        raise TimeoutError(f"{name}: required visible content missing (last: {state})")

    previous = None
    proof = []
    for name in ("launch", "relaunch"):
        shell("am", "start", "-W", "-a", "android.intent.action.MAIN",
              "-c", "android.intent.category.LAUNCHER", "-n", package + "/.MainActivity",
              timeout=90)
        process = pid()
        if process == previous:
            raise RuntimeError("Process was not replaced")
        locale = await_view(name, process)
        await_view(name + "-detail", process, locale)
        if proof and locale != proof[0]["locale"]:
            raise RuntimeError("Locale changed across restart")
        proof.append({"episode": name, "pid": int(process), "locale": locale})
        if pid() != process:
            raise RuntimeError("Process lost after opening detail")
        if name == "launch":
            shell("am", "force-stop", package)
            stopped = adb("shell", "pidof", package, check=False)
            if stopped.returncode != 1 or stopped.stdout.strip():
                raise RuntimeError("Could not verify process stop")
            log(stopped=process)
            previous = process
    outputs = {}
    for stage in ("launch", "launch-detail", "relaunch", "relaunch-detail"):
        for suffix in ("xml", "png"):
            path = out / f"{stage}.{suffix}"
            data = path.read_bytes()
            if not data:
                raise RuntimeError(f"Missing evidence: {path.name}")
            outputs[path.name] = hashlib.sha256(data).hexdigest()
    result = {
        "authority": "EMULATOR_ONLY_NOT_RELEASE_VERIFICATION",
        "device": serial,
        "package": package,
        "recipe": recipe_id,
        "display": list(display_size),
        "episodes": proof,
        "evidenceSha256": outputs,
    }
    (out / "navigation.json").write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
    print(f"EMULATOR_ACCEPTANCE_PASS package={package} recipe={recipe_id} detail=2")


if __name__ == "__main__":
    smoke(sys.argv[1], sys.argv[2], Path(sys.argv[3]), Path(sys.argv[4]))
