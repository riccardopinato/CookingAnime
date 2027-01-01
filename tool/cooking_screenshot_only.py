#!/usr/bin/env python3
"""Actual IT screenshot-only smoke. Do not treat this as Store or physical QA."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import struct
import subprocess
import time
import unittest
import xml.etree.ElementTree as ET
from zipfile import ZipFile
import zlib

from android_emulator_acceptance import fixture, classify, norm, png_size

ROOT = Path(__file__).resolve().parents[1]
PKG = "com.riccardopinato.animekitchen"
SIZE = (1080, 1920)
DENSITY = 360  # 480dp phone-width fixture; preserve raw requested 9:16 pixels.
BASE = "04db53eba607bf5254eb20e918dd6ff0dc8da843"
BRANCH = "refs/heads/ci/cooking-screenshot-only-20270101-r6"
REPO = "riccardopinato/CookingAnime"
PATHS = frozenset({".github/workflows/cooking-screenshot-only.yml", "tool/cooking_screenshot_only.py"})
NAMES = ("01-cooking.png", "02-cooking-next.png", "03-ingredients.png", "04-shopping.png")
STATES = ("actual guided recipe step 1", "actual guided recipe step 2 after step 1 completion",
          "actual expanded recipe ingredients", "actual populated recipe shopping list")
TERMS = ("Il castello errante di Howl", "Howl's Moving Castle", "Calcifer",
         "A Whisker Away", "Angel Beats!", "Verified appearance", "Presenza verificata",
         "Ispirato a", "Riferimento anime")
SHA = re.compile(r"[a-f0-9]{40}\Z")


def require(ok, msg):
    if not ok:
        raise RuntimeError(msg)


def run(*args, timeout=30, check=True):
    return subprocess.run(args, cwd=ROOT, timeout=timeout, check=check, capture_output=True)


def git(*args):
    return run("git", *args).stdout.decode().strip()


def digest(b):
    return hashlib.sha256(b).hexdigest()


def scope_ok(event, source, actual, base, repo, ref, paths):
    return (event == "push" and repo == REPO and ref == BRANCH and
            bool(SHA.fullmatch(source)) and source == actual and base == BASE and
            len(paths) == len(PATHS) and frozenset(paths) == PATHS)


def scope():
    e = os.environ
    source = e["COOKING_SOURCE_SHA"]
    require(e.get("GITHUB_SHA") == source == e["COOKING_WORKFLOW_SHA"] == e["COOKING_EVENT_SHA"],
            "workflow/event/head source mismatch")
    parents=git("rev-list","--parents","-n","1","HEAD").split()
    require(len(parents)==2 and parents==[source,BASE],"exact one-parent main baseline required")
    paths=git("diff","--name-only","--no-renames",BASE,source).splitlines()
    require(scope_ok(e["GITHUB_EVENT_NAME"],source,git("rev-parse","HEAD"),BASE,
                     e["GITHUB_REPOSITORY"],e["GITHUB_REF"],paths),"exact source/scope mismatch")
    require(set(git("diff","--name-status","--no-renames",BASE,source).splitlines())=={"A\t"+path for path in PATHS},
            "new ordinary source paths only")
    for path in sorted(PATHS):
        require(re.fullmatch(r"100644 blob [a-f0-9]{40}\t"+re.escape(path),git("ls-tree",source,"--",path)),
                "only regular non-executable source files admitted")
    print("SCREENSHOT_SCOPE_PASS", source)


def signer(report):
    prefix = r"(?:Signer #1|[Vv][123] Signer(?: #1)?)(?::)?"
    digests = re.findall(rf"^{prefix} certificate SHA-256 digest:\s*([0-9a-fA-F]{{64}})\s*$", report, re.M)
    dns = re.findall(rf"^{prefix} certificate DN:\s*(.+)$", report, re.M)
    require(len(digests) == len(dns) == 1 and
            sum("certificate SHA-256 digest:" in line for line in report.splitlines()) == 1 and
            sum("certificate DN:" in line for line in report.splitlines()) == 1,
            "ambiguous debug certificate output")
    require(re.search(r"(?:^|,\s*)CN=Android Debug(?:,|$)", dns[0]) and
            not re.search(r"(?im)\bSigner\s+#(?:[2-9]|[1-9][0-9]+)\b", report) and
            all(n == "1" for n in re.findall(r"(?im)^Number of signers:\s*(\d+)\s*$", report)),
            "APK is not a single Android Debug signer")
    return digests[0].lower()


def canon(s):
    return norm(s.replace("’", "'").replace("‘", "'"))


def nodes(xml):
    result = []
    for n in ET.fromstring(xml).iter("node"):
        if n.get("package") != PKG or n.get("visible-to-user") == "false":
            continue
        coords = re.findall(r"-?\d+", n.get("bounds", ""))
        if len(coords) != 4:
            continue
        l, t, r, b = map(int, coords)
        l, t, r, b = max(0, l), max(0, t), min(SIZE[0], r), min(SIZE[1], b)
        if l >= r or t >= b:
            continue
        # Flutter SelectableText may expose a single multiline Android node.
        # Keep each line for exact button taps AND the joined text of this same
        # attribute; do not concatenate unrelated nodes into false evidence.
        text_values = [n.get(k, "") for k in ("text", "content-desc")]
        labels = {canon(line) for value in text_values for line in value.splitlines() if line.strip()}
        labels.update(canon(value) for value in text_values if value.strip())
        result.append((labels, ((l+r)//2, (t+b)//2), n.get("clickable") == "true" and n.get("enabled") != "false"))
    return result


def labels(ns):
    return set().union(*(n[0] for n in ns))


def seen(ns, term, partial=False):
    needle = canon(term)
    return any(needle in s for s in labels(ns)) if partial else needle in labels(ns)


def point(ns, term):
    matches = {p for text, p, active in ns if canon(term) in text and active}
    return next(iter(matches)) if len(matches) == 1 else None


def neutral(ns, terms=TERMS):
    ls = labels(ns)
    return bool(ls) and not any(canon(term) in s for term in terms for s in ls)


def cooking_flags(ns, copy, title, first_step, terms=TERMS, step=1):
    # Positive fresh-state signals. The title/progress/step are visible text;
    # the step prefix is checked within one actual semantic attribute.
    return {
        "no_reference": neutral(ns, terms),
        "mode": seen(ns, copy["cookingModeLaunch"]),
        "title": seen(ns, title),
        "progress": seen(ns, copy["cookingProgressLabel"]),
        "step_one": seen(ns, copy["cookingStepLabel"] + f" {step} / 5", True),
        "first_step": seen(ns, canon(first_step)[:45], True),
    }


def cooking(ns, copy, title, first_step, terms=TERMS):
    return all(cooking_flags(ns, copy, title, first_step, terms).values())


def step_two_flags(ns, copy, title, second_step, terms=TERMS):
    flags = cooking_flags(ns, copy, title, second_step, terms, step=2)
    flags["not_previous_step"] = not seen(ns, copy["cookingStepLabel"] + " 1 / 5", True)
    flags["not_shopping"] = not seen(ns, copy["navShopping"])
    return flags


def recipe_ingredients_flags(ns, copy, ingredients, terms=TERMS):
    return {"no_reference_labels": neutral(ns, terms),
            "mode": seen(ns, copy["cookingModeLaunch"]),
            "ingredients": seen(ns, copy["ingredientsTitle"]),
            "two_real_ingredients": sum(seen(ns, x, True) for x in set(ingredients)) >= 2,
            "not_shopping": not seen(ns, copy["navShopping"]),
            "not_detail": not seen(ns, copy["shoppingAddRecipe"])}


def unobscured_target(ns, term, overlay=None):
    p = point(ns, term)
    if p is None:
        return None
    if overlay and (seen(ns, overlay, True) or not 100 < p[1] < SIZE[1]-200):
        return None
    return p


def shopping(ns, copy, title, ingredients, terms=TERMS):
    return neutral(ns, terms) and seen(ns, copy["navShopping"]) and seen(ns, copy["addItem"]) and \
           seen(ns, title, True) and not seen(ns, copy["shoppingEmptyTitle"]) and \
           sum(seen(ns, x, True) for x in ingredients) >= 2


def focused(raw):
    matches = re.findall(r"(?m)^\s*mCurrentFocus=Window\{[^\n]*?\bu\d+\s+([^/\s}]+)/([^\s}]+)\}", raw)
    return len(matches) == 1 and matches[0] in ((PKG, ".MainActivity"), (PKG, PKG+".MainActivity"))


def validate_png(raw):
    require(png_size(raw)==SIZE and raw.startswith(b"\x89PNG\r\n\x1a\n") and 45<=len(raw)<=8*1024*1024,
            "PNG size/signature rejected")
    pos=8; bpp=None; ended=False; phase="header"; anc=set(); compressed=bytearray()
    allowed={b"sRGB": lambda b: len(b)==1 and b[0]<=3,
             b"gAMA": lambda b:b==struct.pack(">I",45455),
             b"cHRM": lambda b:b==struct.pack(">8I",31270,32900,64000,33000,30000,60000,15000,6000)}
    while pos<len(raw):
        require(pos+12<=len(raw),"truncated PNG chunk")
        length=struct.unpack_from(">I",raw,pos)[0];end=pos+12+length
        require(end<=len(raw),"truncated PNG payload")
        name=raw[pos+4:pos+8];payload=raw[pos+8:end-4]
        require(zlib.crc32(name+payload)&0xffffffff==struct.unpack_from(">I",raw,end-4)[0],"PNG CRC")
        if name==b"IHDR":
            require(phase=="header" and length==13,"invalid PNG header ordering")
            w,h,depth,typ,comp,filt,interlace=struct.unpack(">IIBBBBB",payload)
            require((w,h)==SIZE and depth==8 and typ in (2,6) and comp==filt==interlace==0,"unexpected PNG encoding")
            bpp=3 if typ==2 else 4;phase="ancillary"
        elif name in allowed:
            require(phase=="ancillary" and name not in anc and allowed[name](payload),
                    "unapproved or malformed PNG color metadata")
            anc.add(name)
        elif name==b"IDAT":
            require(phase in ("ancillary","data") and bpp is not None,"invalid PNG IDAT order")
            compressed.extend(payload);phase="data"
        elif name==b"IEND":
            require(phase=="data" and length==0 and end==len(raw),"PNG IEND or trailing bytes")
            ended=True;phase="end"
        else:
            raise RuntimeError("unapproved PNG chunk; possible private metadata")
        pos=end
    require(ended and bpp and compressed,"PNG payload missing")
    stride=SIZE[0]*bpp+1;expected=stride*SIZE[1];codec=zlib.decompressobj()
    decoded=codec.decompress(compressed,expected+1)
    require(codec.eof and not codec.unused_data and not codec.unconsumed_tail
        and len(decoded)==expected and all(decoded[i]<=4 for i in range(0,expected,stride)),
        "invalid PNG scanlines")


def capture():
    scope()
    e = os.environ
    out = ROOT/"build/cooking-screenshot-only"
    require(not out.exists(), "output is not fresh")
    apk = ROOT/"build/app/outputs/flutter-apk/app-debug.apk"
    require(apk.is_file(), "debug APK missing")
    sdk = Path(e.get("ANDROID_HOME") or e["ANDROID_SDK_ROOT"])
    aapt = sorted(sdk.glob("build-tools/*/aapt"), key=lambda p: tuple(int(x) for x in re.findall(r"\d+",p.parent.name)))[-1]
    badging = run(str(aapt),"dump","badging",str(apk)).stdout.decode()
    m = re.search(r"(?m)^package: name='([^']+)' versionCode='(\d+)' versionName='([^']+)'",badging)
    require(m and m[1]==PKG and m[2]=="10" and m[3]=="0.10.0" and re.search(r"(?m)^application-debuggable$",badging) and
            re.search(r"(?m)^native-code:.*'x86_64'",badging), "APK identity or ABI mismatch")
    require(not re.search(r"(?m)^uses-permission[^\n]*(?:com.android.vending.BILLING|com.google.android.gms.permission.AD_ID)",badging),
            "commercial monetization permission")
    cert = signer(run(str(aapt.with_name("apksigner")),"verify","--print-certs",str(apk)).stdout.decode())
    with ZipFile(apk) as archive:
        require("lib/x86_64/libflutter.so" in archive.namelist(), "emulator ABI unavailable")
        recipe, langs = fixture(archive)
    require(recipe=="recipe_000001", "reviewed fixture changed")
    source = json.loads((ROOT/"authoring/recipes/recipe_000001.json").read_text())
    copy, title, description = langs["it"]
    localized = source["locales"]["it"]
    require(localized["title"]==title and len(source["steps"])==5, "fixture mismatch")
    ingredients = [item["name"] for item in localized["ingredients"].values()]
    first_step = localized["steps"][source["steps"][0]["id"]]
    second_step = localized["steps"][source["steps"][1]["id"]]
    terms = TERMS+(source["inspirationTitle"],)+tuple(r["workTitle"] for r in source["animeReferences"])
    serial = run("adb","get-serialno").stdout.decode().strip()
    require(re.fullmatch(r"emulator-\d+",serial), "not an emulator")

    def adb(*args,timeout=30,check=True):
        return run("adb","-s",serial,*args,timeout=timeout,check=check)

    def shell(*args,timeout=30):
        return adb("shell",*args,timeout=timeout).stdout.decode(errors="replace").strip()

    def emulator_identity():
        return (any(shell("getprop", k)=="1" for k in ("ro.boot.qemu","ro.kernel.qemu")) and
                shell("getprop","ro.build.version.sdk")=="35" and
                shell("getprop","ro.product.cpu.abi")=="x86_64" and
                run("adb","get-serialno").stdout.decode().strip()==serial)
    require(emulator_identity(),"not disposable Android 35 x86_64 QEMU")
    shell("cmd","connectivity","airplane-mode","enable")
    shell("svc","wifi","disable")
    shell("svc","data","disable")
    def offline_snapshot():
        return (shell("settings","get","global","airplane_mode_on")=="1"
                and shell("settings","get","global","wifi_on")=="0"
                and shell("settings","get","global","mobile_data")=="0"
                and bool(re.search(r"(?im)^\s*Wifi is disabled\s*$",shell("cmd","wifi","status")))
                and bool(re.search(r"(?im)^\s*Active default network: (none|null)\s*$",shell("dumpsys","connectivity"))))
    def initial_offline():
        for _ in range(20):
            if offline_snapshot():
                time.sleep(1)
                if offline_snapshot():return
            time.sleep(1)
        raise RuntimeError("initial stable offline boundary not verified")
    def network_guard():
        # No reassertion or recovery after app installation. Any transition
        # terminates the capture, with no artifact uploaded.
        require(offline_snapshot(),"offline boundary lost")
        time.sleep(1)
        require(offline_snapshot(),"offline boundary not stable")
    initial_offline()
    shell("wm","size","1080x1920")
    shell("wm","density",str(DENSITY))
    shell("settings","put","system","font_scale","1.0")
    shell("settings","put","system","accelerometer_rotation","0")
    shell("settings","put","system","user_rotation","0")
    shell("cmd","uimode","night","no")
    def display_guard():
        require(bool(re.search(r"(?m)^Override size: 1080x1920\s*$",shell("wm","size")))
            and bool(re.search(r"(?m)^Override density: 360\s*$",shell("wm","density")))
            and float(shell("settings","get","system","font_scale"))==1.0
            and shell("settings","get","system","accelerometer_rotation")=="0"
            and shell("settings","get","system","user_rotation")=="0","wrong display")
    display_guard()
    shell("input","keyevent","KEYCODE_WAKEUP")
    shell("wm","dismiss-keyguard")
    require(f"package:{PKG}" not in shell("pm","list","packages",PKG).splitlines(), "app already present; no replace or clear")
    network_guard();require(emulator_identity(),"emulator changed before install")
    adb("install",str(apk),timeout=180)
    network_guard();require(emulator_identity(),"emulator changed after install")
    pkg = shell("dumpsys","package",PKG)
    require(set(re.findall(r"(?m)^\s*versionCode=(\d+)\b",pkg))=={m[2]} and
            set(re.findall(r"(?m)^\s*versionName=(.+?)\s*$",pkg))=={m[3]}, "installed version mismatch")
    network_guard();display_guard()
    shell("am","start","-W","-a","android.intent.action.MAIN","-c","android.intent.category.LAUNCHER",
          "-n",PKG+"/.MainActivity",timeout=90)
    network_guard();display_guard()
    pid = shell("pidof",PKG)
    require(pid.isdigit(), "unique live process missing")

    fresh_flags={}
    def fresh():
        # Sanitized flags only: never emit XML, actual UI text or screenshots
        # when the requested state cannot be demonstrated.
        fresh_flags.clear()
        fresh_flags.update({k:False for k in ("same_pid","foreground","unique_dump","xml_read","post_identity","parsed")})
        fresh_flags["same_pid"]=shell("pidof",PKG)==pid
        fresh_flags["foreground"]=focused(shell("dumpsys","window","displays"))
        # Diagnostic only: a separate window view can distinguish focus
        # reporting differences from an actual foreign foreground.
        fresh_flags["secondary_window_foreground"]=focused(shell("dumpsys","window","windows"))
        if not (fresh_flags["same_pid"] and fresh_flags["foreground"]):
            return None
        path = f"/data/local/tmp/cooking-shot-{time.monotonic_ns()}.xml"
        try:
            d = adb("shell","uiautomator","dump",path,timeout=18,check=False)
            fresh_flags["unique_dump"]=d.returncode==0 and bool(re.search(rb"dumped to:\s*"+re.escape(path.encode())+rb"(?=\s|$)",d.stdout+d.stderr))
            if not fresh_flags["unique_dump"]:
                return None
            xml = adb("exec-out","cat",path,check=False)
            fresh_flags["xml_read"]=xml.returncode==0 and bool(xml.stdout)
            fresh_flags["post_identity"]=shell("pidof",PKG)==pid and focused(shell("dumpsys","window","displays"))
            if not (fresh_flags["xml_read"] and fresh_flags["post_identity"]):
                return None
            n=nodes(xml.stdout)
            fresh_flags["parsed"]=True
            return xml.stdout,n
        except (ET.ParseError, subprocess.TimeoutExpired):
            return None
        finally:
            adb("shell","rm","-f",path,check=False)

    def wait(stage,predicate,timeout=75,diagnostic=None):
        until = time.monotonic()+timeout
        attempts=0
        samples=0
        last={}
        ever={}
        while time.monotonic()<until:
            s=fresh()
            attempts+=1
            if s:
                samples+=1
                if diagnostic:
                    last={k:bool(v) for k,v in diagnostic(s[1]).items()}
                    for k,v in last.items():
                        ever[k]=ever.get(k,False) or v
                if predicate(s): return s
            time.sleep(1)
        if diagnostic:
            print("COOKING_SCREENSHOT_DIAGNOSTICS",json.dumps({
                "stage":stage,"attempts":attempts,"fresh_samples":samples,
                "fresh_last":fresh_flags,"predicates_last":last,"predicates_ever":ever
            },sort_keys=True),flush=True)
        raise RuntimeError("actual UI state not verified: "+stage)

    def tap(s,term):
        p=point(s[1],term)
        require(p,"UI target absent or ambiguous")
        shell("input","tap",str(p[0]),str(p[1]))

    def tap_when(stage,term):
        tap(wait(stage,lambda s: point(s[1],term) is not None),term)

    def scroll(direction="down"):
        require(direction in ("up","down"), "invalid scroll direction")
        start, end = ("1500","650") if direction=="down" else ("650","1500")
        shell("input","swipe","540",start,"540",end,"550")
        time.sleep(1)

    def seek(stage, predicate, route=None, overlay=None, diagnostic=None):
        # Check current viewport, reverse toward top, then scan forward.
        # The only success is a fresh predicate match, not a presumed position.
        directions = (None,) + ("up",)*4 + ("down",)*8
        for direction in directions:
            sample = wait(stage, lambda s: bool(labels(s[1])) and
                          (not route or route(s[1])) and
                          (not overlay or not seen(s[1],overlay,True)),
                          timeout=25, diagnostic=diagnostic)
            if predicate(sample[1]): return sample
            if direction is not None:
                scroll(direction)
        return wait(stage, lambda s: bool(labels(s[1])) and
                    (not route or route(s[1])) and predicate(s[1]) and
                    (not overlay or not seen(s[1],overlay,True)),
                    timeout=20, diagnostic=diagnostic)

    def find_scroll(stage,term,overlay=None,route=None):
        return seek(stage,lambda n:unobscured_target(n,term,overlay) is not None,
                    route=route,overlay=overlay)

    def catalog(s):
        state,locale,_=classify(s[0],PKG,langs,SIZE)
        return locale if state in ("CATALOG","EXPLORE") else None

    def catalog_diagnostic(n):
        return {"app_labels": bool(labels(n)),
                "it_explore": seen(n,copy["exploreTagline"]),
                "it_filter_anime": seen(n,copy["filterAllAnime"]),
                "it_filter_difficulty": seen(n,copy["filterAllDifficulty"]),
                "any_locale_explore": any(seen(n,c["exploreTagline"]) for c,_,_ in langs.values()),
                "any_locale_filters": any(seen(n,c["filterAllAnime"]) and seen(n,c["filterAllDifficulty"])
                                          for c,_,_ in langs.values()),
                "onboarding": bool(labels(n)&{"get started","skip","welcome","inizia","salta","benvenuto"}),
                "localized_error": any(seen(n,c[k]) for c,_,_ in langs.values()
                                       for k in ("errorTitle","emptyCatalogTitle","noResultsTitle","retry"))}
    initial=wait("catalog",lambda s: catalog(s) is not None,120,diagnostic=catalog_diagnostic)
    cur=catalog(initial)
    if cur!="it":
        local=langs[cur][0]
        tap(initial,local["settingsTitle"])
        tap_when("manual language",local["languageManual"])
        # Device may switch to saved English when selecting Manual; use actual settings locale.
        def settings_lang(s):
            matches=[c for c,_,_ in langs.values() if seen(s[1],c["settingsTitle"]) and seen(s[1],c["settingsTheme"])]
            return matches[0] if len(matches)==1 else None
        settled=wait("manual language settings",lambda s: settings_lang(s) is not None and
                     point(s[1],settings_lang(s)["languageEnglish"]) is not None)
        local=settings_lang(settled)
        tap(settled,local["languageEnglish"])
        tap_when("Italian option",local["languageItalian"])
        wait("Italian settings",lambda s: seen(s[1],copy["settingsTitle"]) and seen(s[1],copy["settingsTheme"]))
        shell("input","keyevent","4")
    wait("Italian catalog",lambda s: catalog(s)=="it")
    tap(find_scroll("actual recipe card",title),title)
    wait("detail route",lambda s: not seen(s[1],copy["navRecipes"]) and not seen(s[1],copy["filterAllAnime"]))
    for _ in range(5):
        d=wait("recipe detail",lambda s: bool(labels(s[1])))
        if seen(d[1],title) and seen(d[1],description,True): break
        scroll()
    else:
        raise RuntimeError("real recipe title and description not verified")
    tap(find_scroll("add recipe to shopping",copy["shoppingAddRecipe"]),copy["shoppingAddRecipe"])
    # The detail source shows a SnackBar after this action. Do not hit the
    # adjacent cooking CTA while the transient message overlays its region.
    tap(find_scroll("unobscured guided cooking action",copy["cookingModeLaunch"],
                    overlay=copy["shoppingAddedFromRecipe"]),copy["cookingModeLaunch"])

    shots={}
    def raw(name,stage,predicate,diagnostic=None):
        network_guard();display_guard();require(emulator_identity(),"emulator changed")
        before=wait(stage,lambda s: predicate(s[1]),diagnostic=diagnostic)
        network_guard()
        data=adb("exec-out","screencap","-p").stdout
        validate_png(data)
        after=fresh()
        network_guard();display_guard();require(emulator_identity(),"emulator changed")
        require(after and predicate(after[1]) and labels(before[1])==labels(after[1]), "post-capture UI mismatch")
        shots[name]=data

    def cooking_diagnostic(n):
        flags=cooking_flags(n,copy,title,first_step,terms)
        flags["reset_marker"]=seen(n,copy["cookingResetProgress"])
        flags["detail_add_visible"]=point(n,copy["shoppingAddRecipe"]) is not None
        return flags
    def cooking_route(n):
        return (seen(n,copy["cookingModeLaunch"]) and not seen(n,copy["navShopping"])
                and not seen(n,copy["shoppingAddRecipe"]))
    first = lambda n:cooking(n,copy,title,first_step,terms)
    seek("Italian cooking step position",first,route=cooking_route,
         diagnostic=cooking_diagnostic)
    raw(NAMES[0],"Italian cooking step",first,diagnostic=cooking_diagnostic)
    tap(find_scroll("mark step one completed",copy["cookingMarkDone"],route=cooking_route),copy["cookingMarkDone"])
    wait("step one complete",lambda s: cooking_route(s[1]) and seen(s[1],copy["cookingMarkedDone"]))
    tap(find_scroll("actual next step",copy["cookingNext"],route=cooking_route),copy["cookingNext"])
    def second_flags(n):
        return step_two_flags(n,copy,title,second_step,terms)
    second = lambda n:all(second_flags(n).values())
    seek("Italian cooking step two position",second,route=cooking_route,diagnostic=second_flags)
    raw(NAMES[1],"Italian cooking step two",second,diagnostic=second_flags)
    tap(find_scroll("recipe ingredients accordion",copy["ingredientsTitle"],route=cooking_route),copy["ingredientsTitle"])
    def ingredient_flags(n):
        return recipe_ingredients_flags(n,copy,ingredients,terms)
    expanded = lambda n:all(ingredient_flags(n).values())
    seek("expanded ingredients position",expanded,route=cooking_route,diagnostic=ingredient_flags)
    raw(NAMES[2],"Italian recipe ingredients",expanded,diagnostic=ingredient_flags)
    shell("input","keyevent","4")
    wait("returned detail",lambda s: point(s[1],copy["cookingModeLaunch"]) is not None or present_detail(s, title, copy))
    shell("input","keyevent","4")
    tap_when("actual shopping navigation",copy["navShopping"])
    raw(NAMES[3],"populated shopping",lambda n:shopping(n,copy,title,ingredients,terms))
    network_guard();display_guard();require(emulator_identity(),"emulator changed before artifact")
    require(set(shots)==set(NAMES) and len({digest(s) for s in shots.values()})==len(NAMES),
            "offline/final evidence mismatch")
    # Keep raw screenshots only after all four screens succeed, no screenshots on failure.
    manifest={"authority":"EMULATOR_ONLY_NOT_RELEASE_VERIFICATION","app":"Cooking Anime",
              "source_sha":git("rev-parse","HEAD"),"source_tree":git("rev-parse","HEAD^{tree}"),
              "workflow_sha":e["COOKING_WORKFLOW_SHA"],"event_sha":e["COOKING_EVENT_SHA"],
              "repository":e["GITHUB_REPOSITORY"],"run_id":e["GITHUB_RUN_ID"],"run_attempt":e["GITHUB_RUN_ATTEMPT"],
              "test_run_url":f'https://github.com/{e["GITHUB_REPOSITORY"]}/actions/runs/{e["GITHUB_RUN_ID"]}',
              "package":PKG,"variant":"ephemeral_debug_not_distributed","version_code":m[2],"version_name":m[3],
              "apk_sha256":digest(apk.read_bytes()),"debug_certificate_sha256":cert,
              "device":"API35 x86_64 Pixel 7 Pro emulator","android_build_fingerprint":shell("getprop","ro.build.fingerprint"),
              "locale":"it","font_scale":"1.0","display":list(SIZE),"density":DENSITY,"theme":"system light requested",
              "network":"airplane/no-default-network","recipe":recipe,"fixture":"disposable; real native UI taps; no user account",
              "reviewer_decision":"NOT_VERIFIED","rights_clearance":"NOT_VERIFIED","store_ready":False,
              "screenshots":[{"file":n,"screen_id":Path(n).stem,
                              "width":SIZE[0],"height":SIZE[1],"bytes":len(shots[n]),"sha256":digest(shots[n]),
                              "state":STATES[NAMES.index(n)],
                              "known_reference_semantic_labels_absent_before_after":True,
                              "visual_rights_review":"NOT_VERIFIED"} for n in NAMES]}
    out.mkdir(parents=True)
    for n in NAMES: (out/n).write_bytes(shots[n])
    (out/"manifest.json").write_text(json.dumps(manifest,indent=2)+"\n")
    require({p.name for p in out.iterdir()}==set(NAMES)|{"manifest.json"} and
            sum(p.stat().st_size for p in out.iterdir())<=32*1024*1024+64*1024,"artifact allowlist/size mismatch")
    # Detailed manifest stays local; run log retains only safe PNG evidence.
    print("COOKING_SCREENSHOT_SAFE_EVIDENCE", json.dumps({
        "source_sha": manifest["source_sha"], "run_id": manifest["run_id"],
        "screenshots": [{"file": item["file"], "sha256": item["sha256"],
                         "width": item["width"], "height": item["height"]}
                        for item in manifest["screenshots"]],
        "visual_rights_review": "NOT_VERIFIED", "store_ready": False}, sort_keys=True))
    print("COOKING_SCREENSHOT_CAPTURE_PASS",manifest["source_sha"])


def present_detail(sample,title,copy):
    return seen(sample[1],title) and not seen(sample[1],copy["cookingProgressLabel"]) and not seen(sample[1],copy["navRecipes"])


class Tests(unittest.TestCase):
    def test_scope(self):
        src="a"*40
        self.assertTrue(scope_ok("push",src,src,BASE,REPO,BRANCH,list(PATHS)))
        for p in ([],list(PATHS)+["lib/main.dart"],list(PATHS)[:1],["tool/cooking_screenshot_only.py"]*2):
            self.assertFalse(scope_ok("push",src,src,BASE,REPO,BRANCH,p))
        self.assertFalse(scope_ok("push",src,"b"*40,BASE,REPO,BRANCH,list(PATHS)))
        self.assertFalse(scope_ok("push",src,src,"b"*40,REPO,BRANCH,list(PATHS)))
        self.assertFalse(scope_ok("pull_request",src,src,BASE,REPO,BRANCH,list(PATHS)))
        self.assertFalse(scope_ok("push",src,src,BASE,"other/repo",BRANCH,list(PATHS)))
        self.assertFalse(scope_ok("push",src,src,BASE,REPO,"refs/heads/main",list(PATHS)))

    def test_signing(self):
        h="a"*64
        for lead in ("Signer #1","V2 Signer:"):
            self.assertEqual(signer(f"{lead} certificate DN: CN=Android Debug, O=Android, C=US\n{lead} certificate SHA-256 digest: {h}\n"),h)
        for x in ("",f"Signer #1 certificate DN: CN=Production\nSigner #1 certificate SHA-256 digest: {h}",
                  f"V2 Signer: certificate DN: CN=Android Debug\nV2 Signer: certificate SHA-256 digest: {h}\nNumber of signers: 2",
                  f"Unknown: certificate DN: CN=Android Debug\nUnknown: certificate SHA-256 digest: {h}"):
            with self.assertRaises(RuntimeError): signer(x)

    def test_focus(self):
        x=f"mCurrentFocus=Window{{abc u0 {PKG}/.MainActivity}}"
        self.assertTrue(focused(x))
        self.assertFalse(focused(x.replace("MainActivity","OtherActivity")))
        self.assertFalse(focused("mCurrentFocus=null"))
        self.assertFalse(focused(x+"\n"+x))

    def test_xml(self):
        xml=f'<hierarchy><node package="{PKG}" bounds="[10,20][30,40]" clickable="true" text="Ricetta"/><node package="{PKG}" bounds="[1081,0][1100,40]" clickable="true" text="Out"/><node package="{PKG}" bounds="[0,0][50,40]" visible-to-user="false" text="Hidden"/><node package="other" bounds="[0,0][100,100]" text="Other"/></hierarchy>'
        n=nodes(xml.encode())
        self.assertEqual(point(n,"ricetta"),(20,30))
        self.assertEqual(labels(n),{"ricetta"})
        self.assertIsNone(point(n+[({"ricetta"},(1,1),True)],"ricetta"))

    def test_multiline_semantics(self):
        c=dict(cookingModeLaunch="Modalità cucina",cookingProgressLabel="Progresso",cookingStepLabel="Passaggio")
        title="Uova in padella"
        step="Scalda una padella in ghisa o dal fondo pesante a fuoco medio"
        def sample(body):
            return nodes((f'<hierarchy><node package="{PKG}" bounds="[0,0][100,100]" content-desc="Modalità cucina&#10;Uova in padella&#10;Progresso&#10;Passaggio 1 / 5"/>'
                          +body+'</hierarchy>').encode())
        a=sample(f'<node package="{PKG}" bounds="[0,100][100,200]" text="Scalda una padella in ghisa&#10;o dal fondo pesante a fuoco medio"/>')
        self.assertTrue(cooking(a,c,title,step))
        b=sample(f'<node package="{PKG}" bounds="[0,100][100,200]" text="Scalda una padella in ghisa"/><node package="{PKG}" bounds="[0,200][100,300]" text="o dal fondo pesante a fuoco medio"/>')
        self.assertFalse(cooking(b,c,title,step))
        flags=cooking_flags(b,c,title,step)
        self.assertFalse(flags["first_step"])
        self.assertTrue(all(v for k,v in flags.items() if k!="first_step"))
        denied=sample(f'<node package="{PKG}" bounds="[0,100][100,200]" text="Scalda una padella in ghisa&#10;o dal fondo pesante a fuoco medio&#10;Howl’s&#10;Moving Castle"/>')
        self.assertFalse(cooking(denied,c,title,step))

    def test_unobscured_target(self):
        n=[({"modalità cucina"},(540,1200),True)]
        self.assertEqual(unobscured_target(n,"Modalità cucina","Ingredienti aggiunti"),(540,1200))
        self.assertIsNone(unobscured_target(n+[({"ingredienti aggiunti"},(540,1800),False)],"Modalità cucina","Ingredienti aggiunti"))
        self.assertIsNone(unobscured_target([({"modalità cucina"},(540,1850),True)],"Modalità cucina","Ingredienti aggiunti"))

    def test_screens(self):
        c=dict(cookingModeLaunch="Modalità cucina",cookingProgressLabel="Progresso",cookingStepLabel="Passaggio",
               navShopping="Spesa",addItem="Aggiungi",shoppingEmptyTitle="Vuota")
        def n(*x):return [(set(map(canon,x)),(1,2),True)]
        t, step="Uova in padella", "Scalda una padella e aggiungi il burro"
        a=n("Modalità cucina",t,"Progresso","Passaggio 1 / 5",step)
        self.assertTrue(cooking(a,c,t,step))
        self.assertFalse(cooking(a+n("Il castello errante di Howl"),c,t,step))
        self.assertFalse(cooking(n("Modalità cucina",t,"Progresso","Passaggio 1 / 5"),c,t,step))
        b=n("Spesa","Aggiungi",t,"2 Uova fresche grandi","Burro")
        self.assertTrue(shopping(b,c,t,["Uova fresche grandi","Burro"]))
        self.assertFalse(shopping(b+n("Verified appearance: Howl’s Moving Castle"),c,t,["Uova fresche grandi","Burro"]))
        self.assertFalse(shopping(n("Spesa","Aggiungi",t,"Burro"),c,t,["Uova fresche grandi","Burro"]))
        self.assertFalse(shopping(b+n("Vuota"),c,t,["Uova fresche grandi","Burro"]))

    def test_step_two_and_ingredients(self):
        c=dict(cookingModeLaunch="Modalità cucina",cookingProgressLabel="Progresso",
               cookingStepLabel="Passaggio",navShopping="Spesa",ingredientsTitle="Ingredienti",
               shoppingAddRecipe="Aggiungi alla spesa")
        def ns(*labels):
            return [(set(map(canon,labels)),(1,2),True)]
        title, step="Uova in padella", "Aggiungi le uova e cuoci lentamente"
        base=("Modalità cucina",title,"Progresso","Passaggio 2 / 5",step)
        self.assertTrue(all(step_two_flags(ns(*base),c,title,step).values()))
        for invalid in (base[:-1], base+("Passaggio 1 / 5",), base+("Spesa",),
                        base+("Presenza verificata",),
                        ("Modalità cucina",title,"Progresso","Passaggio 1 / 5",step)):
            self.assertFalse(all(step_two_flags(ns(*invalid),c,title,step).values()))
        expected=["Burro","Uova fresche grandi"]
        good=("Modalità cucina","Ingredienti","2 Uova fresche grandi","Burro")
        self.assertTrue(all(recipe_ingredients_flags(ns(*good),c,expected).values()))
        for invalid in (good[:-1], good[1:], good+("Spesa",),
                        good+("Aggiungi alla spesa",),good+("Riferimento anime",)):
            self.assertFalse(all(recipe_ingredients_flags(ns(*invalid),c,expected).values()))
        self.assertFalse(all(recipe_ingredients_flags(ns("Modalità cucina","Ingredienti","Burro"),
                                                      c,["Burro","Burro"]).values()))

    def test_png(self):
        def chunk(name,data): return struct.pack(">I",len(data))+name+data+struct.pack(">I",zlib.crc32(name+data)&0xffffffff)
        png=b"\x89PNG\r\n\x1a\n"+chunk(b"IHDR",struct.pack(">IIBBBBB",*SIZE,8,6,0,0,0))
        png+=chunk(b"IDAT",zlib.compress(bytes((SIZE[0]*4+1)*SIZE[1])))+chunk(b"IEND",b"")
        validate_png(png)
        valid_color=png[:33]+chunk(b"sRGB",b"\x00")+png[33:]
        validate_png(valid_color)
        for meta in (chunk(b"tEXt",b"secret\x00private"),chunk(b"iTXt",b"private"),
                     chunk(b"eXIf",b"private"),chunk(b"iCCP",b"profile"),chunk(b"sRGB",b"\x04"),
                     chunk(b"sRGB",b"\x00")*2):
            with self.assertRaises(RuntimeError):validate_png(png[:33]+meta+png[33:])
        damaged=bytearray(png)
        damaged[40]^=1
        for p in (damaged,png[:-1],png+b"junk"):
            with self.assertRaises((RuntimeError,ValueError)):validate_png(p)


if __name__=="__main__":
    p=argparse.ArgumentParser()
    g=p.add_mutually_exclusive_group(required=True)
    for arg in ("check-scope","capture","self-test"):g.add_argument("--"+arg,action="store_true")
    a=p.parse_args()
    if a.check_scope:scope()
    elif a.capture:capture()
    else:unittest.main(argv=[__file__])
