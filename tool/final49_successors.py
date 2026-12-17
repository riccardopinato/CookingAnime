"""Resolve the repository-owned Final49 assertions without rewriting v1.

The five historical byte pins and each admitted successor release are independent
of the manifests they authenticate. This is an offline repository QA contract,
not a runtime editor, digital signature, or an approval from the Factory Golden.
"""
from __future__ import annotations

from collections import Counter
from dataclasses import dataclass
from hashlib import sha256
import json
from pathlib import Path
import re
from urllib.parse import urlsplit

HISTORIC = {
    "review_group_01.json": "1ce23dad4173c12a8ec82696c5767b237b8dcd6d1e52b2ddf02ab3a2652967f5",
    "review_group_02.json": "18a77d3f03e37526eba395092e67eb14b37f3ef9f6bda8cf1cc264bcabb5da0f",
    "review_group_03.json": "f04c2772c8e4cc768aa4ba734a7e7cba8c841e5a6e08a6b85deb8c4f57f07850",
    "review_group_04.json": "fb43bdb1f65ebba2aea37e6db767c0d79aed221136b97f96eb46d4fcfa53310d",
    "review_group_05.json": "c5c3ba6176e89029bf0681ca962a0adb7f6d1a7aa01cccf2aa22a7fd7f69f4f1",
}
WAVE_PATH = "tool/fast_track_wave77_corrections.json"
WAVE_SHA256 = "9cd571ccfd94229de06ff716810678d7e9636055a83fe7be24255c708963c8c9"
REVISION_PATH = "tool/final49/successors_v2.json"
REVISION_SHA256 = "4f943423d2fbc7b363da62c14b87271de1d5f08646378f807da70f63ac839de7"
SOURCE = "bcaccd12a0d09912f33cef60248098646db3949a"
SOURCE_TREE = "10d3961b65b72fa850528f3fa5f8b263371c0bf3"
FACTORY = "d6b081c3ba374a580bd25248e6e9efe72f5a318f"
LOCALES = ("it", "en", "es", "fr", "de", "pt")
COUNTS = {"it": 5, "en": 19, "es": 118, "fr": 21, "de": 185, "pt": 123}
P0_KEYS = {
    ("recipe_000093", "de", "steps/step_5"),
    ("recipe_000093", "es", "steps/step_5"),
    ("recipe_000095", "es", "steps/step_1"),
    ("recipe_000095", "pt", "steps/step_1"),
}
OFFICIAL = {"www.fda.gov", "www.foodsafety.gov", "www.cdc.gov"}
Key = tuple[str, str, str]


class ContractError(ValueError):
    """The active exact witness cannot be established."""


def require(condition, message: str):
    if not condition:
        raise ContractError(message)


def _unique_object(pairs):
    result = {}
    for key, value in pairs:
        require(key not in result, f"Duplicate JSON key: {key}")
        result[key] = value
    return result


def _read_pinned(root: Path, path: str, expected: str) -> dict:
    data = (root / path).read_bytes()
    require(sha256(data).hexdigest() == expected, f"Final49 byte pin mismatch: {path}")
    document = json.loads(data, object_pairs_hook=_unique_object)
    require(isinstance(document, dict), f"Expected Final49 object: {path}")
    return document


def _text_hash(value: str) -> str:
    return sha256(value.encode("utf-8")).hexdigest()


def _valid_hex(value, size: int) -> bool:
    return isinstance(value, str) and re.fullmatch(rf"[0-9a-f]{{{size}}}", value) is not None


@dataclass(frozen=True)
class Final49:
    groups: tuple[dict, ...]
    wave77: dict
    historical: dict[Key, tuple[str, str]]
    successors: dict[Key, str]
    minimum_versions: dict[str, int]

    def expected(self, recipe: str, locale: str, field: str) -> str:
        key = recipe, locale, field
        original = self.historical[key][1]
        return self.successors.get(key, original)

    def require_current_version(self, recipe: str, version: int):
        require(type(version) is int and version >= self.minimum_versions.get(recipe, 1),
                f"Stale source version for Final49: {recipe}")


def _parse_revision(revision: dict, historical: dict[Key, tuple[str, str]]):
    """Validate the schema and predecessor links of the already pinned v2 file."""
    required = {"schemaVersion", "revision", "predecessorRevision", "scope", "authority",
                "sourceCommit", "sourceTree", "factoryBaseline", "predecessorFixturesSha256",
                "wave77Sha256", "reusedProposalSha256", "predecessorPacks", "recipeProvenance", "corrections"}
    require(set(revision) == required, "Unknown or missing Final49 revision field")
    require(type(revision["schemaVersion"]) is int and revision["schemaVersion"] == 1
            and type(revision["revision"]) is int and revision["revision"] == 2
            and type(revision["predecessorRevision"]) is int and revision["predecessorRevision"] == 1
            and revision["scope"] == "CookingAnime.Final49"
            and revision["authority"] == "repository-owner:c04:2026-12-16", "Invalid Final49 authority/version")
    require((revision["sourceCommit"], revision["sourceTree"], revision["factoryBaseline"])
            == (SOURCE, SOURCE_TREE, FACTORY), "Invalid Final49 predecessor tree or Factory pin")
    require(revision["predecessorFixturesSha256"] == HISTORIC and revision["wave77Sha256"] == WAVE_SHA256
            and _valid_hex(revision["reusedProposalSha256"], 64), "Invalid Final49 predecessor custody")
    packs = revision["predecessorPacks"]
    require(isinstance(packs, dict) and set(packs) == set(LOCALES), "Incomplete Final49 predecessor packs")
    for locale, info in packs.items():
        require(isinstance(info, dict) and set(info) == {"path", "blob", "sha256"}
                and info["path"] == f"assets/catalog/locales/{locale}.json"
                and _valid_hex(info["blob"], 40) and _valid_hex(info["sha256"], 64),
                f"Invalid Final49 predecessor pack: {locale}")
    versions = {}
    provenance = revision["recipeProvenance"]
    require(isinstance(provenance, dict) and len(provenance) == 14, "Wrong Final49 recipe scope")
    for recipe, info in provenance.items():
        require(re.fullmatch(r"recipe_\d{6}", recipe) and isinstance(info, dict)
                and set(info) == {"path", "blob", "sha256", "fromVersion", "toVersion"}
                and info["path"] == f"authoring/recipes/{recipe}.json"
                and _valid_hex(info["blob"], 40) and _valid_hex(info["sha256"], 64)
                and type(info["fromVersion"]) is int and type(info["toVersion"]) is int
                and info["fromVersion"] >= 1 and info["toVersion"] == info["fromVersion"] + 1,
                f"Invalid Final49 version provenance: {recipe}")
        versions[recipe] = info["toVersion"]
    rows = revision["corrections"]
    require(isinstance(rows, list) and len(rows) == 35, "Wrong Final49 correction count")
    active = {}
    required_row = {"id", "locale", "field", "introducedContentVersion", "historicalFixture", "before",
                    "beforeSha256", "after", "afterSha256", "severity", "reason", "sources"}
    for row in rows:
        require(isinstance(row, dict) and set(row) == required_row
                and all(isinstance(row[x], str) for x in ("id", "locale", "field")), "Invalid Final49 record")
        key = row["id"], row["locale"], row["field"]
        recipe, locale, field = key
        require(key in historical and key not in active and recipe in versions, f"Unexpected Final49 field: {key}")
        fixture, original = historical[key]
        require(row["historicalFixture"] == fixture and row["before"] == original
                and row["beforeSha256"] == _text_hash(original), f"Wrong Final49 original: {key}")
        after = row["after"]
        require(isinstance(after, str) and after.strip() and after != original
                and row["afterSha256"] == _text_hash(after), f"Wrong Final49 successor text digest: {key}")
        require(type(row["introducedContentVersion"]) is int and row["introducedContentVersion"] == versions[recipe]
                and row["severity"] == ("P0" if key in P0_KEYS else "P1")
                and isinstance(row["reason"], str) and row["reason"].strip(), f"Invalid Final49 approval metadata: {key}")
        sources = row["sources"]
        origin = f"https://github.com/riccardopinato/CookingAnime/blob/{SOURCE}/authoring/recipes/{recipe}.json"
        require(isinstance(sources, list) and sources and all(isinstance(u, str) for u in sources)
                and sources[0] == origin and len(sources) == len(set(sources)), f"Missing Final49 source: {key}")
        for url in sources[1:]:
            parsed = urlsplit(url)
            require(parsed.scheme == "https" and parsed.netloc in OFFICIAL and parsed.path.startswith("/"),
                    f"Unapproved Final49 source domain: {key}")
        require(key not in P0_KEYS or len(sources) > 1, f"No primary food-safety source: {key}")
        active[key] = after
    require(P0_KEYS <= active.keys() and set(versions) == {k[0] for k in active}, "Incomplete Final49 C04 coverage")
    return active, versions


def load_final49(root: Path) -> Final49:
    groups = tuple(_read_pinned(root, f"tool/final49/{file}", sha) for file, sha in HISTORIC.items())
    wave = _read_pinned(root, WAVE_PATH, WAVE_SHA256)
    historical = {}
    for filename, group in zip(HISTORIC, groups):
        def remember(key: Key, value: str):
            require(key not in historical and isinstance(value, str) and value.strip(), f"Bad Final49 v1 field: {key}")
            historical[key] = (filename, value)
        for recipe, locales in group["fixes"].items():
            for locale, steps in locales.items():
                for step, value in steps.items():
                    remember((recipe, locale, f"steps/{step}"), value)
        for recipe, locales in group.get("ingredientFixes", {}).items():
            for locale, ingredients in locales.items():
                for ingredient, fields in ingredients.items():
                    remember((recipe, locale, f"ingredients/{ingredient}/name"), fields["name"])
    require(len(historical) == 474 and Counter(l for _, l, f in historical if f.startswith("steps/")) == COUNTS,
            "Final49 v1 witness count changed")
    revision = _read_pinned(root, REVISION_PATH, REVISION_SHA256)
    active, versions = _parse_revision(revision, historical)
    return Final49(groups, wave, historical, active, versions)
