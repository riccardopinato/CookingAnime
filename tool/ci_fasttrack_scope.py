#!/usr/bin/env python3
"""Classify *all* changed files before choosing source-only or full release CI.

Unresolved/absent git base, unknown paths and manual dispatch are FULL.
Only source content/artwork data (not code, workflow or package config) get FAST.
"""
from __future__ import annotations

import argparse
import json
import re
import subprocess
from pathlib import Path


def classify(paths: list[str]) -> str:
    if not paths or len(paths) != len(set(paths)):
        return "FULL"
    image = False
    for p in paths:
        if p.startswith("/") or ".." in Path(p).parts:
            return "FULL"
        if re.fullmatch(r"authoring/recipes/recipe_\d{6}\.json", p):
            continue
        if re.fullmatch(r"assets/catalog/(?:locales/)?[a-zA-Z0-9_.-]+\.json", p):
            continue
        if p == "authoring/catalog.json":
            continue
        if re.fullmatch(r"assets/recipe_artwork/recipe_\d{6}\.jpe?g", p):
            image = True
            continue
        if p in {"authoring/assets/manifest.json", "authoring/artwork/style_policy.json",
                 "authoring/artwork/rework_queue_20261127.json"}:
            image = True
            continue
        return "FULL"
    return "IMAGE" if image else "CONTENT"


def changed_paths(base: str) -> list[str] | None:
    if not re.fullmatch("[0-9a-f]{40}", base or "") or base == "0" * 40:
        return None
    try:
        try:
            subprocess.run(["git", "cat-file", "-e", base + "^{commit}"],
                           check=True, capture_output=True)
        except subprocess.CalledProcessError:
            subprocess.run(["git", "fetch", "--no-tags", "--depth=1", "origin", base],
                           check=True, capture_output=True, timeout=90)
        diff = subprocess.run(
            ["git", "diff", "--name-only", "--diff-filter=ACDMRTUXB", base, "HEAD"],
            check=True, capture_output=True, text=True, timeout=45,
        )
        return [s for s in diff.stdout.splitlines() if s]
    except (subprocess.CalledProcessError, subprocess.TimeoutExpired, OSError):
        return None


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--base", default="")
    parser.add_argument("--force-full", action="store_true")
    parser.add_argument("--github-output", type=Path)
    args = parser.parse_args()
    paths = None if args.force_full else changed_paths(args.base)
    mode = classify(paths) if paths is not None else "FULL"
    result = {
        "mode": mode,
        "full": str(mode == "FULL").lower(),
        "image": str(mode in ("IMAGE", "FULL")).lower(),
        "changedFiles": len(paths) if paths is not None else None,
        "fallbackFull": paths is None,
    }
    if args.github_output:
        with args.github_output.open("a", encoding="utf-8") as out:
            for k in ("mode", "full", "image"):
                out.write(k + "=" + str(result[k]) + "\n")
    print("FASTTRACK_CI_SCOPE", json.dumps(result, sort_keys=True))


if __name__ == "__main__":
    main()
