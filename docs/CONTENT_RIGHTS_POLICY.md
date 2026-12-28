# Content and rights policy

The app is intended to be monetizable, but editorial tracking must stay proportionate to the actual workflow.

## Recipe workflow

Production recipes may be:

- `original`: created for this app;
- `inspired`: created from a dish, scene, idea or culinary reference;
- `adapted`: developed from recipe/reference material supplied for editorial processing.

When reference material is supplied, it is treated as culinary/editorial input. Raw copied prose, scans, screenshots, PDFs or book/site text remain transient working material and should not be committed to the repository.

The committed authoring record contains normalized culinary facts and fresh app editorial wording rather than source prose reproduced or sentence-by-sentence paraphrased for publication.

The catalog records only `contentOrigin` plus an optional internal `sourceNote`; F2 does not introduce a heavy recipe-provenance database.

The project does not claim that rewriting/paraphrasing source expression automatically transfers copyright ownership.

## Duplicate/variant review

Similarity analysis compares normalized recipe structure to prevent accidental duplicate publication. It is not a rights determination.

A similarity score never authorizes automatic deletion, overwrite or publication. Ambiguous/blocking cases require an explicit review decision tied to the compared content fingerprints.

## Visual/media rule

Prefer:

- original food photography;
- original illustrations/branding;
- verified public-domain or rights-compatible source material;
- licensed third-party assets when intentionally acquired.

Authoring image references resolve through a small asset registry recording `original | public_domain | licensed`.

Do not ship anime screenshots, posters, manga panels, logos, music or modern character artwork without a rights basis.

F3C decorative characters use original procedural Flutter illustrations of traditional Japanese/Chinese archetypes. The implementation does not copy or reference a specific modern anime/game character design. Future imported character artwork must still be separately verified as original, public-domain/rights-compatible or licensed.

## References to works

Factual titles of anime/manga or traditional works may be stored as inspiration/reference metadata. The product should not imply official affiliation, sponsorship or endorsement.

## Historical F3 baseline

F3 shipped the first 10 production recipes from the user-provided reference document as fresh editorial rebuilds, plus original procedural recipe artwork and decorative folklore mascots. The synthetic authoring fixture remains preview/test-only and is restored out of the production catalog after preview builds.

## Source inventory — 28 December 2026 (not a rights approval)

At `b8390d03e7882121b2932cddcb59aa02d38c69e6`, the runtime [catalog](../assets/catalog/recipes.json) contains 162 unique records, all with runtime status `published` (bundled in the catalog, not published to a store). There are 161 records labeled `adapted` and one `inspired`. The catalog has 274 work-reference entries: 10 labeled `verified_appearance`, 13 `recurring_association` and 251 `inspired`. These are source classifications, not independent evidence that a referenced appearance or rights claim has been verified.

The [asset register](../authoring/assets/manifest.json) contains 160 entries labeled `original` and semantically approved; all match the corresponding runtime recipe ID, image path and content version. Recipes 153 and 155 have no image asset and use the existing deterministic fallback. These labels and version joins establish recorded provenance and editorial correspondence only, not ownership, a license, or legal approval.

Before commercial submission, use the existing [release handoff](../release-kit/OWNER_HANDOFF_C07.md) with the following source-specific checks:

- Reconcile the 161 adapted records against their available source notes and editorial provenance. Culinary facts and newly written expression must remain distinct; neither the supplied cookbook nor a reference title grants rights to reproduce protected text, translations, scans or artwork. Preserve any missing or ambiguous evidence as unresolved.
- Review work-reference claims and actual store/app presentation against the references policy above. Prioritize the 10 `verified_appearance` entries and ensure that names, artwork and marketing do not imply official affiliation; if authenticity or rights cannot be evidenced, do not treat a catalog label as permission to publish.
- Reconcile the 160 artwork records and the two fallback cases; retain the exact image/content versions and resolve any ownership or license uncertainty before approval. Semantic approval is not rights approval.

The [F3K Italian review policy](../authoring/f3k_it_hardening_51_162.json) retains its 112/112 translation gate. [Culinary review PR #44](https://github.com/riccardopinato/CookingAnime/pull/44) is a draft with 112 recipes and 10 reusable components awaiting qualified human review; these technical counts do not certify culinary safety. The commercial HOLD in #107 and all existing release, rights and human-review gates remain unchanged.
