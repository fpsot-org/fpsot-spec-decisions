# Changelog

All notable changes to this specification are listed here.
The format follows [Keep a Changelog 1.1.0](https://keepachangelog.com/en/1.1.0/),
and versions follow [Semantic Versioning 2.0.0](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.3.0] - 2026-12-16

### Changed (breaking)

- The class `Profile` of `model/decisions.yaml` is now `DecisionProfile`, so that it no longer clashes with the profile classes of other FPSOT models. A tool or a model that names `Profile` must use the new name; the profile files themselves do not change (DEC-011).

### Changed

- The model imports release v0.2.0 of the data types model; its copy replaces `model/imports/data-types.yaml` unchanged.
- The model no longer defines its own `OpaqueId`, `SemanticVersion`, `Sha256Digest`, `LanguageTag`, `Any` and `LegalSource`, and uses the shared definitions of the data types model instead (DAT-090). The patterns are the same.
- `LegalSource` gains the optional `citation` of the shared definition (DAT-098), beside `uri` and `otherLanguageUris`. Every record that was valid stays valid; `examples/check-examples.py` accepts a citation with spaces.
- DEC-038 points, as information only, to the open data page of the integrations specification (INT-093), which shows how to describe a release of decision rules as a DCAT dataset.
- The `examples` job of the continuous integration installs its tools with the action `setup-example-tools` of `fpsot-org/GitHub-Actions`, and `examples/test-examples.sh` validates the profiles and the example files against the LinkML model. With `FPSOT_EXAMPLE_TOOLS=required`, which that action sets, a missing LinkML, rdflib or pyshacl fails the run instead of skipping a step.
- The model is version 0.3.0.
- DEC-061 does not apply to a deemed record of DEC-049, whose result the law draws from the expiry of a clock; DEC-043 lets a deemed record revise a referred record without a review step. Without this, a deemed record at a level that asks for human review, such as levels 3 and 4 of the `ca-federal` profile, could meet neither rule.

### Added

- DEC-049 and the optional slot `DecisionRecord.deemed`: a record whose result the expiry of a clock produced sets `deemed` to `true`, is `decided` and `fully-automated`, names no review step and names the clock expiry among its inputs by reference. A record that a person decided or confirmed never sets it. The permits specification (PRM-086) and the case specification (CAS-065) rely on this mark.
- The example `examples/deemed/decision-record-deemed.json` of a deemed acceptance, its checks in `examples/check-examples.py`, and three test cases: a person-decided record marked deemed, a deemed record with a human degree, and a deemed record without the clock expiry by reference.
- DEC-067: where a profile level or a decision type asks for human review and a clock of the decision type has a deemed effect, the service refers the record with `human-review-required` before the expiry, and the deemed record revises that referral with no review step. `examples/check-examples.py` refuses a deemed record at such a level that revises no such referral.
- The deemed check now asks for the input named `clock-expiry` by reference; any other input by reference, such as the application set, no longer meets it.
- Three more test cases: a deemed record whose only input by reference is the application set, a deemed record at level 3 of `ca-federal` that revises no referral, and the same record revising the referral, which passes.
- A question for counsel on whether the law accepts a deemed result under human review, or asks for an attestation.

### Fixed

- The source of decree 2017-330 in `jurisdictions/fr.yaml` links to the archived copy of its text, since the publisher's page now refuses link checks.

## [0.2.0] - 2026-11-18

### Changed

- The review-step event no longer carries the identifier of the person who reviewed (DEC-072, API-102); consumers read the review step through the record.
- `Notice.recourseChannels` lists objects with a code, a contact and an optional deadline (DEC-057); the separate `recourseDeadline` is gone.
- "The stricter setting" of two profiles now has a defined order (DEC-011).
- Only review steps that kept or changed the result count toward the degree of automation, gating and dual review (DEC-060, DEC-061).
- A record should mark at least one principal reason, and the limit of four applies under `allReasons` too (DEC-053).
- `otherText` is a list of texts written by a person, each with its language tag (DEC-054, DMO-024).
- Replay "as decided" of a reviewed record checks the recorded steps instead of reproducing the reviewer's judgment (DEC-047).
- The example reason code `household-size` became two codes that name a factor and its direction.

### Added

- `Notice.createdAt` and `updatedAt`; `DecisionType.reviewWindow` (DEC-034) and `declaredScoreInputs` (DEC-028).
- Example schemes for referral reasons, change causes and fact codes, checked by `examples/check-examples.py`, with 12 more test cases.
- Notes that a released concept scheme also needs Turtle (VOC-050), and that code-keyed artifacts are published versions outside DMO-021.

### Fixed

- Links to the Camunda forum and the ir-catala labels point to archived copies, as both sites refuse the CI runners.

## [0.1.0] - 2026-11-15

### Added

- Scope, roles, the capability boundary, legal status and conformance DEC-001 to DEC-006: any technique is in scope; rule provider, decision service and deploying body; provider discovery, defaults and override precedence left to the future capability specification, with four outcomes that every provider meets; no claim of legal compliance; pinned versions; suites that check output only.
- Jurisdiction profiles DEC-010 to DEC-014: the description of a decision type; the `core`, `ca-federal`, `ca-qc`, `fr` and `eu-ai-high-risk` profiles as data files in `profiles/`, each released apart from the core; impact levels; no production without the impact assessments that a profile names.
- Decision contract DEC-020 to DEC-028: a language-neutral form and a plain Java binding with a sealed result; the effective date and the record time in the context; deterministic providers; the four result kinds `decided`, `referred`, `insufficient-information` and `not-applicable`; no adverse outcome from a missing fact; reachable discretion and hardship; cliff-edge flags; no undeclared risk scores.
- Rule versions DEC-030 to DEC-038: metadata with legal sources and interpretation status, named presumptions, every needed version in the artifact, a bitemporal resolver, retroactive changes as new linked decisions, dated parameter files, and publication of rules.
- Decision records DEC-040 to DEC-048: one record for each result in the form of `model/decisions.yaml`, aligned with PROV-O, with each field taken from the specification that owns it; one identifier across record, event and seal; input values kept; append-only revisions; three separate stores; sealing under the signed records specification; retention; replay as decided and as corrected; traces by reference.
- Reasons and notices DEC-050 to DEC-058: factor-named reason codes from a concept scheme, no generic reasons, ordered reasons with values and cited provisions, at most four principal reasons, `other` only from a person in both languages, exact counterfactual values, notices rendered at notice time and sealed, notice controls of the profiles, and a published general explanation.
- Human review DEC-060 to DEC-066: the degree of automation derived from review steps, gating by impact level, review steps as their own records with identity actors, override and stop functions, dual review, engagement evidence behind a privacy impact assessment, and override statistics without identities.
- Interfaces and events DEC-070 to DEC-073: results as successful responses, business events without personal values, three CloudEvents types with their schemas in `registry/events/`, and authorized, audited access to records.
- Testing and conformance DEC-080 to DEC-086: scenarios with dates and cited provisions, frozen corpora, property invariants, a data-driven decision conformance suite, replacement under TST-045, baseline and override comparison, and the declaration of a DMN provider.
- Informative pages on a five-level rules as code maturity scale, defined by FPSOT, with notes on engines to watch, and on questions for counsel.
- The LinkML model `model/decisions.yaml`, with the evaluation context and the result of the contract, the decision record built from that result, and a copy of the data types model.
- Examples for a fictional housing benefit: a decision type, a reason scheme, two rule versions, a parameter set, a referred record, a review step, the final record that revises it, a notice, an event and a feature in English and French, with a check script and its test, run by the `examples` job of the continuous integration.
- Comparison data with international and European Union rows, and rows for Canada, Québec and France.
- How-to guide that puts a decision type under the specification.

### Known gaps

- The generated forms of the model under DMO-014 and DMO-015 are deferred to the conformance suite.
- The `model/examples/` folder of DMO-017 is deferred to the conformance suite; the examples sit in `examples/` for now.

[Unreleased]: https://github.com/fpsot-org/fpsot-spec-decisions/compare/v0.3.0...HEAD
[0.3.0]: https://github.com/fpsot-org/fpsot-spec-decisions/compare/v0.2.0...v0.3.0
[0.2.0]: https://github.com/fpsot-org/fpsot-spec-decisions/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/fpsot-org/fpsot-spec-decisions/releases/tag/v0.1.0
