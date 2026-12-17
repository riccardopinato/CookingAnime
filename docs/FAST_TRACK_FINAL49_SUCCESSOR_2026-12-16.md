# Cooking Anime Final49 — successor v2 (C04)

This owner-authorized, app-scoped editorial revision extends the [Final49
contract](FAST_TRACK_FINAL49_2026-11-21.md). The five v1 review inputs and the
Wave77 scope remain immutable, including their SHA-256 digests, reviewed IDs,
471 instruction and three ingredient witnesses, and safety/structure assertions.
This does not promote or amend a Factory Golden, approve release, or change
commercial HOLD. Factory bootstrap: `d6b081c3ba374a580bd25248e6e9efe72f5a318f`.

## Admission and enforcement

- V2 authorizes exactly the 35 keyed corrections (14 recipes) documented in
  `tool/final49/successors_v2.json`. Each entry records locale, field, v1
  fixture and exact value, new exact value, both text digests, reason, sources,
  severity and the content version that introduced the change.
- The ledger also names the immediate predecessor `bcaccd12a0d09912f33cef60248098646db3949a`,
  its tree, and the previous authoring file and locale pack blobs and SHA-256
  digests. Source and generated runtime values were each read from that commit
  and checked against v1 before admitting a successor. `git show <sha>:<path>`
  reproduces those checks without trusting a mutable branch name. The original
  four Final49 tests remain runnable unmodified on that historic tree.
- `tool/final49_successors.py` independently pins the five original files, the
  Wave77 scope and the reviewed v2 ledger bytes. Mere presence of a new ledger
  or coherent recalculation of row hashes does not authorize anything. The
  existing `test_fast_track_final49.py` still asserts all counts and all 474
  field matches in both the authoring record and generated locale pack; 439
  use v1 and 35 require their approved v2 text. Recipe-specific safety checks
  and all 49 × 6 source/runtime structure checks are retained. The test also
  rejects stale content versions for the recipes changed in v2.
- A missing ledger or byte mismatch is a validation failure, never a fallback.
  Duplicate fields/keys, a false predecessor, unknown fields, wrong version
  progression, changed hashes and missing food-safety provenance are rejected.
  Authority is ordinary source-control review of an explicit, independently
  pinned revision, not a signature, automated certification, or an editor for
  arbitrary text.
- A future revision needs explicit permission and its own reviewed, immutable
  ledger and pin, with a demonstrable predecessor chain. It may not change
  v1 or replace the v2 file in place. V2 implements no automatic v3 discovery.

## C04 outcome and verification

- The four former P0 fields are explicit **at the operative step**: #93 DE/ES
  ordinary egg reaches 71.1 °C; deliberate soft egg requires pasteurized product
  explicitly suitable without cooking. #95 ES/PT starts with fully cooked
  chicken and an egg with firm white/yolk, or a suitably labelled pasteurized
  product for a soft yolk. #69 now refers to the egg quantity for the chosen
  servings (two at base servings), not a fixed number across scaled quantities.
- #108 is separate from the successor ledger: the 372-minute cooking estimate
  sums the existing timed heat stages of scratch broth (10 + up to 360 + 2).
  Its 40-minute prep and 30-minute soak are distinct; untimed steps and advance
  toppings are not represented as a guaranteed elapsed total. Other wait-stage
  advisories are not reclassified as cooking or silently suppressed.
- Source recipe IDs, shopping labels/quantities, servings, step IDs and timers,
  artwork files/rights/review dates and commercial settings are unchanged. The
  compiler regenerates runtime content; changed text versions carry forward only
  the explicitly checked correspondence with the same dish artwork. This is not
  evidence of culinary, physical-device, monetization or Store certification.

```bash
python3 tool/compile_recipe_catalog.py --check
python3 tool/validate_structure.py
python3 tool/validate_recipe_catalog.py
python3 -m unittest discover -s tool/tests -p 'test_*.py'
flutter analyze
flutter test
```

Require the existing exact-tree Development and actual Android catalog/detail
navigation checks. No new workflow or bypass is introduced by this revision.
