#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# Tests examples/check-examples.py: the repository passes, and each broken copy fails
# for the reason that its case names. Each case copies the files that the check reads,
# breaks one rule, and expects the check to report that rule. When linkml-validate is on the
# PATH, the profiles, the decision type, the parameter set, the decision records, the review
# step and the notice are also validated against the LinkML model.
#
# FPSOT_EXAMPLE_TOOLS=required, which the action setup-example-tools of fpsot-org/GitHub-Actions
# sets in CI, makes a missing LinkML, rdflib or pyshacl fail the run. Without it, as on a
# workstation, the steps that need a missing tool are skipped with a note.
set -uo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
check="$here/examples/check-examples.py"
fail=0
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

missing=""
command -v linkml-validate >/dev/null 2>&1 || missing="$missing linkml-validate"
python3 -c 'import rdflib' >/dev/null 2>&1 || missing="$missing rdflib"
python3 -c 'import pyshacl' >/dev/null 2>&1 || missing="$missing pyshacl"
if [ -n "$missing" ] && [ "${FPSOT_EXAMPLE_TOOLS:-}" = required ]; then
  echo "FAIL: FPSOT_EXAMPLE_TOOLS=required, but these tools are missing:$missing"
  echo "Install them with the action setup-example-tools of fpsot-org/GitHub-Actions, or unset the variable."
  exit 1
fi

if ! python3 -I "$check" "$here"; then
  echo "FAIL: the repository itself does not pass"; fail=1
fi

# LinkML validation against the model.
if command -v linkml-validate >/dev/null 2>&1; then
  lfail=0
  lv() {
    local out
    if ! out=$(linkml-validate -s "$here/model/decisions.yaml" -C "$1" "$2" 2>&1); then
      echo "FAIL: linkml-validate $1 ${2#"$here"/}:"; echo "$out" | head -5; lfail=1
    fi
  }
  for f in "$here"/profiles/*.yaml; do lv DecisionProfile "$f"; done
  lv DecisionType "$here/examples/decision-type.yaml"
  for f in "$here"/examples/parameters/*.yaml; do lv ParameterSet "$f"; done
  for f in "$here"/examples/decision-record*.json "$here"/examples/deemed/decision-record*.json; do lv DecisionRecord "$f"; done
  for f in "$here"/examples/review-step*.json; do lv ReviewStep "$f"; done
  for f in "$here"/examples/notice*.json; do lv Notice "$f"; done
  if [ $lfail -eq 0 ]; then echo "ok: linkml-validate accepts the profiles and the example files"; else fail=1; fi
else
  echo "note: linkml-validate is not installed, so only the structural check runs"
fi

# case_fails NAME EXPECTED-REGEX PYTHON: the script runs in a copy of the repository.
case_fails() {
  local name=$1 want=$2 script=$3 dir="$tmp/$1" out
  mkdir -p "$dir"
  cp -r "$here/model" "$here/profiles" "$here/registry" "$here/examples" "$dir/"
  (cd "$dir" && python3 -I -c "import json, yaml
def rj(p): return json.load(open(p, encoding='utf-8'))
def wj(p, d): json.dump(d, open(p, 'w', encoding='utf-8'), indent=2, ensure_ascii=False)
def ry(p): return yaml.safe_load(open(p, encoding='utf-8'))
def wy(p, d): yaml.safe_dump(d, open(p, 'w', encoding='utf-8'), allow_unicode=True, sort_keys=False)
R1, R2, S, N, E = 'examples/decision-record-1.json', 'examples/decision-record-2.json', 'examples/review-step.json', 'examples/notice.json', 'examples/decision-event.json'
$script") || { echo "FAIL: case $name: the setup script failed"; fail=1; return; }
  if out=$(python3 -I "$check" "$dir" 2>&1); then
    echo "FAIL: case $name passed but should fail"; fail=1
  elif ! grep -qE -- "$want" <<<"$out"; then
    echo "FAIL: case $name failed for another reason:"; echo "$out" | head -5; fail=1
  else
    echo "ok: case $name fails"
  fi
}

case_fails missing-rule-set 'ruleSet is required unless the result is not-applicable because no rule version resolved \(DEC-035\)' \
  'd = rj(R1); del d["ruleSet"]; wj(R1, d)'
case_fails not-applicable-hides-rule-version 'resolves for the dates of the record, so the record must name it in ruleSet \(DEC-035\)' \
  'd = rj(R1); d["resultKind"] = "not-applicable"; [d.pop(k) for k in ("ruleSet", "referralReason", "recommendedOutcome")]; wj(R1, d)'
case_fails five-principal-reasons 'principal reasons; give at most four \(DEC-053\)' \
  'd = rj(R2); x = d["reasons"][0]; d["reasons"] = [dict(x, rank=i) for i in range(1, 6)]; wj(R2, d)'
case_fails unknown-reason-code 'not in the reason scheme \(DEC-050\)' \
  'd = rj(R2); d["reasons"][0]["code"] = "income-too-high"; wj(R2, d)'
case_fails generic-reason-code 'generic reason, not a factor \(DEC-051\)' \
  'd = rj("examples/reason-codes.jsonld"); c = dict(d["@graph"][1]); c["skos:notation"] = "not-eligible"; c["@id"] = d["@graph"][0]["@id"] + "/concepts/not-eligible"; d["@graph"].append(c); wj("examples/reason-codes.jsonld", d)'
case_fails other-without-text 'otherText in English and French \(DEC-054\)' \
  'd = rj(R2); d["reasons"][1]["code"] = "other"; wj(R2, d)'
case_fails unresolved-predecessor 'does not resolve to an earlier record \(DEC-043\)' \
  'd = rj(R2); d["predecessorId"] = "0199485a-0000-7000-8000-000000000000"; wj(R2, d)'
case_fails cause-without-predecessor 'both predecessorId and changeCause \(DEC-043\)' \
  'd = rj(R1); d["changeCause"] = "correction"; wj(R1, d)'
case_fails level-3-without-review 'needs a review step before a decided result \(DEC-061\)' \
  'd = rj(R2); del d["reviewStepIds"]; d["automationDegree"] = "fully-automated"; wj(R2, d)'
case_fails degree-not-from-steps 'degree of automation must be human-confirmed, from the review steps \(DEC-060\)' \
  'd = rj(R2); d["automationDegree"] = "fully-automated"; wj(R2, d)'
case_fails referral-decided-without-review 'decided record that revises a referred record must name a review step \(DEC-043\)' \
  'd = rj(R2); del d["reviewStepIds"]; d["automationDegree"] = "fully-automated"; d["changeCause"] = "reprocessing"; wj(R2, d)'
case_fails missing-facts-ended-by-time 'must rest on new inputs or a review step, never on elapsed time alone \(DEC-043\)' \
  'd = rj(R1); d["resultKind"] = "insufficient-information"; d["missingFacts"] = ["household-size"]; [d.pop(k) for k in ("referralReason", "recommendedOutcome")]; wj(R1, d)
d = rj(R2); del d["reviewStepIds"]; d["automationDegree"] = "fully-automated"; d["changeCause"] = "reprocessing"; wj(R2, d)'
case_fails dual-review-one-person 'two review steps by distinct people \(DEC-064\)' \
  'd = ry("examples/decision-type.yaml"); d["dualReview"] = True; wy("examples/decision-type.yaml", d)'
case_fails override-without-reason 'needs an override reason \(DEC-062\)' \
  'd = rj(S); d["agreement"] = False; wj(S, d)'
case_fails prose-in-record 'holds prose; records hold codes and values only \(DEC-056\)' \
  'd = rj(R2); d["reasons"][0]["actualValue"] = "The income of the household is too high"; wj(R2, d)'
case_fails fact-value-in-event 'personal value has no place in an event \(DEC-044\)' \
  'd = rj(E); d["data"]["outcome"] = "53410.00"; wj(E, d)'
case_fails field-not-in-event-schema 'not allowed by the event schema \(API-103\)' \
  'd = rj(E); d["data"]["householdIncome"] = {"amount": "53410.00", "currency": "CAD"}; wj(E, d)'
case_fails event-id-not-record 'event id must be the id of a decision record \(DEC-041\)' \
  'd = rj(E); d["id"] = "01994d84-0000-7000-8000-000000000000"; wj(E, d)'
case_fails overlapping-rule-versions 'cover the same dates \(DEC-035\)' \
  'd = ry("examples/rule-versions.yaml"); d[0]["validity"]["end"] = "2026-10-01"; wy("examples/rule-versions.yaml", d)'
case_fails rule-version-not-approved 'needs the status approved \(DEC-032\)' \
  'd = ry("examples/rule-versions.yaml"); d[1]["interpretationStatus"] = "policy-reviewed"; wy("examples/rule-versions.yaml", d)'
case_fails threshold-not-a-parameter 'is not a parameter value for the effective date \(DEC-037\)' \
  'd = rj(R2); d["reasons"][0]["thresholdValue"] = {"amount": "50500.00", "currency": "CAD"}; wj(R2, d)'
case_fails notice-without-automation 'state that automation took part \(DEC-057\)' \
  'd = rj(N); d["automationNotice"] = False; wj(N, d)'
case_fails missing-impact-assessment 'asks for an impact assessment of kind \(?algorithmic-impact-assessment' \
  'd = ry("examples/decision-type.yaml"); del d["impactAssessments"]; wy("examples/decision-type.yaml", d)'
case_fails unknown-profile-version 'is not in profiles/ \(DEC-012\)' \
  'd = rj(R1); d["profiles"][1]["version"] = "9.0.0"; wj(R1, d)'
case_fails feature-parity 'same tags and steps \(TST-032\)' \
  'p = "examples/features/fr/example-housing-benefit.feature"; s = open(p, encoding="utf-8").read().replace("@example-housing-benefit-002", "@example-housing-benefit-009"); open(p, "w", encoding="utf-8").write(s)'
case_fails feature-without-date 'states no effective date \(DEC-080\)' \
  'p = "examples/features/en/example-housing-benefit.feature"; s = open(p, encoding="utf-8").read().replace("And the effective date \"2026-09-01\"", "And the effective date of the application", 1); open(p, "w", encoding="utf-8").write(s)'
case_fails feature-without-reason-code 'scenario @example-housing-benefit-003 states no reason code \(DEC-080\)' \
  'p = "examples/features/en/example-housing-benefit.feature"; s = open(p, encoding="utf-8").read().replace("      And the principal reason is \"household-income-missing\"\n", ""); open(p, "w", encoding="utf-8").write(s)'

case_fails all-reasons-five-principal 'principal reasons; give at most four \(DEC-053\)' \
  'd = ry("profiles/ca-federal.yaml"); d["levels"][2]["allReasons"] = True; wy("profiles/ca-federal.yaml", d)
d = rj(R2); x = d["reasons"][0]; d["reasons"] = [dict(x, rank=i) for i in range(1, 6)]; wj(R2, d)'
case_fails no-principal-reason 'a result needs at least one principal reason \(DEC-053\)' \
  'd = rj(R1); d["resultKind"] = "insufficient-information"; d["missingFacts"] = ["household-income"]; [d.pop(k) for k in ("referralReason", "recommendedOutcome")]; [x.update(principal=False) for x in d["reasons"]]; wj(R1, d)'
case_fails referral-step-counted-as-decided 'degree of automation must be human-confirmed, from the review steps \(DEC-060\)' \
  's = rj(S); s2 = dict(s, id="01994d7d-0000-7000-8000-000000000001", actorId="staff-1b2c3d4e", action="referred", startedAt="2026-09-15T13:00:00.000Z", completedAt="2026-09-15T13:05:00.000Z", createdAt="2026-09-15T13:05:00.010Z", updatedAt="2026-09-15T13:05:00.010Z"); wj("examples/review-step-0.json", s2)
d = rj(R2); d["reviewStepIds"].insert(0, s2["id"]); d["automationDegree"] = "human-decided"; wj(R2, d)'
case_fails gated-with-only-referral-step 'needs a review step before a decided result \(DEC-061\)' \
  'd = rj(S); d["action"] = "referred"; wj(S, d)
d = rj(R2); d["automationDegree"] = "fully-automated"; wj(R2, d)'
case_fails other-from-confirming-step 'only a person in a review step may give the reason other' \
  'd = rj(R2); d["reasons"][1]["code"] = "other"; d["reasons"][1]["otherText"] = [{"language": "en", "text": "The lease ends before the benefit period."}, {"language": "fr", "text": "Le bail prend fin avant la période de l’allocation."}]; wj(R2, d)'
case_fails other-text-one-language 'otherText in English and French \(DEC-054\)' \
  'd = rj(R2); d["reasons"][1]["code"] = "other"; d["reasons"][1]["otherText"] = [{"language": "en", "text": "The lease ends before the benefit period."}]; wj(R2, d)'
case_fails recourse-when-fully-automated 'give a recourse channel \(DEC-057\)' \
  'd = ry("profiles/ca-federal.yaml"); d["levels"][2]["recourseNotice"] = "required-when-fully-automated"; wy("profiles/ca-federal.yaml", d)
d = rj(N); d["decisionId"] = rj(R1)["id"]; del d["recourseChannels"]; wj(N, d)'
case_fails referral-reason-not-in-scheme 'is not in the scheme of referral reasons \(DEC-026\)' \
  'd = rj(R1); d["referralReason"] = "manual-check"; wj(R1, d)'
case_fails change-cause-not-in-scheme 'is not in the scheme of change causes \(DEC-043\)' \
  'd = rj(R2); d["changeCause"] = "officer-review"; wj(R2, d)'
case_fails missing-fact-not-in-scheme 'fact household-assets is not in the scheme of facts' \
  'd = rj(R1); d["resultKind"] = "insufficient-information"; d["missingFacts"] = ["household-assets"]; [d.pop(k) for k in ("referralReason", "recommendedOutcome")]; wj(R1, d)'
case_fails reviewer-id-in-event '\$\.data\.actorId is not allowed by the event schema \(API-103\)' \
  's = rj(S); wj("examples/decision-event-review-step.json", {"specversion": "1.0", "id": s["id"], "source": "/v1/review-steps", "type": "org.fpsot.decisions.review-step.recorded", "time": s["createdAt"], "datacontenttype": "application/json", "data": {"reviewStepId": s["id"], "decisionId": s["decisionId"], "actorId": s["actorId"], "actorRole": s["actorRole"], "representedPartyId": s["representedPartyId"], "action": s["action"], "agreement": s["agreement"]}})'
case_fails notice-without-timestamps 'createdAt is required in Notice \(DEC-040\)' \
  'd = rj(N); del d["createdAt"]; wj(N, d)'
case_fails person-decided-marked-deemed 'a deemed record names no review step and no person, and its degree is fully-automated \(DEC-049\)' \
  'd = rj(R2); d["deemed"] = True; wj(R2, d)'
case_fails deemed-names-deciding-person 'a deemed record names no review step and no person, and its degree is fully-automated \(DEC-049\)' \
  'p = "examples/deemed/decision-record-deemed.json"; d = rj(p); d["automationDegree"] = "human-decided"; wj(p, d)'
case_fails deemed-without-expiry-reference 'a deemed record names the clock expiry among its inputs by reference \(DEC-049\)' \
  'p = "examples/deemed/decision-record-deemed.json"; d = rj(p); d["inputs"] = [dict(i, value="2026-12-01") for i in d["inputs"]]; [i.pop("reference") for i in d["inputs"]]; wj(p, d)'
case_fails deemed-without-clock-input 'a deemed record names the clock expiry among its inputs by reference \(DEC-049\)' \
  'p = "examples/deemed/decision-record-deemed.json"; d = rj(p); d["inputs"] = [i for i in d["inputs"] if i["name"] != "clock-expiry"]; wj(p, d)'
case_fails deemed-at-review-level-without-referral 'revises the record referred with human-review-required before the expiry \(DEC-067, DEC-043\)' \
  'p = "examples/deemed/decision-record-deemed.json"; d = rj(p); d["profiles"] = [{"code": "core", "version": "0.1.0"}, {"code": "ca-federal", "version": "0.1.0"}]; d["impactLevel"] = "level-3"; wj(p, d)'

# case_passes NAME PYTHON: the changed copy still passes.
case_passes() {
  local name=$1 script=$2 dir="$tmp/$1" out
  mkdir -p "$dir"
  cp -r "$here/model" "$here/profiles" "$here/registry" "$here/examples" "$dir/"
  (cd "$dir" && python3 -I -c "import json, yaml
def rj(p): return json.load(open(p, encoding='utf-8'))
def wj(p, d): json.dump(d, open(p, 'w', encoding='utf-8'), indent=2, ensure_ascii=False)
$script") || { echo "FAIL: case $name: the setup script failed"; fail=1; return; }
  if ! out=$(python3 -I "$check" "$dir" 2>&1); then
    echo "FAIL: case $name should pass:"; echo "$out" | grep FAIL | head -5; fail=1
  else
    echo "ok: case $name passes"
  fi
}

# A deemed record at a level that asks for human review revises the referral made before the expiry (DEC-067).
case_passes deemed-at-review-level-revises-referral \
  'p = "examples/deemed/decision-record-deemed.json"; d = rj(p); d["profiles"] = [{"code": "core", "version": "0.1.0"}, {"code": "ca-federal", "version": "0.1.0"}]; d["impactLevel"] = "level-3"
r = {k: v for k, v in d.items() if k not in ("outcome", "deemed")}
r.update(id="019a7c21-5b3e-7d40-8f12-3a4b5c6d7e00", resultKind="referred", referralReason="human-review-required", recommendedOutcome="granted", inputs=[i for i in d["inputs"] if i["name"] != "clock-expiry"], recordTime="2026-11-20T00:00:00.000Z", startedAt="2026-11-20T00:00:00.120Z", completedAt="2026-11-20T00:00:00.140Z", createdAt="2026-11-20T00:00:00.150Z", updatedAt="2026-11-20T00:00:00.150Z")
wj("examples/deemed/referred-record.json", r)
d["predecessorId"] = r["id"]; d["changeCause"] = "clock-expiry"; wj(p, d)'

[ $fail -eq 0 ] && echo "PASS: every case"
exit $fail
