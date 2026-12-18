#!/usr/bin/env bash
# Daily media sweep: old raw runs and old delivered report media go; undelivered evidence stays, and so
# does the raw run of a run by hand or a feature run (its only evidence on the dashboard), and every raw run
# and report media of an open problem's runs.
. "$(dirname "$0")/lib.sh"
seed_work
echo '[]' > "$STUB_DIR/issues.json"
old() { mkdir -p "$1"; touch -t 202001010000 "$1"; }
old "$WORK_DIR/suite/.e2e/runs/issue-1-candidate"
mkdir -p "$WORK_DIR/suite/.e2e/runs/issue-2-candidate"
# A run by hand's and a feature run's raw runs are their evidence on the dashboard: they stay while their records do.
old "$WORK_DIR/suite/.e2e/runs/rerun-issue-3-c1-1200-1"; old "$WORK_DIR/suite/.e2e/runs/feature-rename-c1-1300"
mkdir -p "$WORK_DIR/reruns/issue-3" "$WORK_DIR/reruns/feature-rename"
echo '{"label":"rerun-issue-3-c1-1200-1","ref":"#3 AC-1","build":"c1","results":{}}' > "$WORK_DIR/reruns/issue-3/rerun-issue-3-c1-1200-1.json"
echo '{"label":"feature-rename-c1-1300","feature":"rename","build":"c1","results":{}}' > "$WORK_DIR/reruns/feature-rename/feature-rename-c1-1300.json"
# An open problem's suite run (work/catalog/keep-runs.txt, by catalog.mjs) stays: its video stays at the finding.
old "$WORK_DIR/suite/.e2e/runs/issue-4-candidate"; mkdir -p "$WORK_DIR/catalog"; echo issue-4-candidate > "$WORK_DIR/catalog/keep-runs.txt"
old "$WORK_DIR/issues/1/report-a-c/media"; touch "$WORK_DIR/issues/1/artifact.id"; touch -t 202001010000 "$WORK_DIR/issues/1/report-a-c/media"
old "$WORK_DIR/issues/2/report-b-c/media"
# An open problem's report media (work/catalog/keep-media.txt, by catalog.mjs) stay, delivered or not, until it closes.
old "$WORK_DIR/regression/c7/report/media"; touch "$WORK_DIR/regression/c7/artifact.id"; touch -t 202001010000 "$WORK_DIR/regression/c7/report/media"
echo regression/c7/report > "$WORK_DIR/catalog/keep-media.txt"
old "$WORK_DIR/security/c1/report/media"; touch "$WORK_DIR/security/c1/artifact.id"; touch -t 202001010000 "$WORK_DIR/security/c1/report/media"
# UI sweep shots: the two newest builds stay for the next comparison, older ones past the window go.
mkdir -p "$WORK_DIR/design/b1/shots" "$WORK_DIR/design/b2/shots" "$WORK_DIR/design/b3/shots"
touch -t 202001010000 "$WORK_DIR/design/b1/shots"; touch -t 202001020000 "$WORK_DIR/design/b2/shots"; touch -t 202001030000 "$WORK_DIR/design/b3/shots"
# The design checks: an old pull request build's map and shots go, a fresh map stays.
old "$WORK_DIR/design-checks/pr-812/b9/map"; old "$WORK_DIR/design-checks/pr-812/b9/shots"
mkdir -p "$WORK_DIR/design-checks/pr-813/b10/map"
# The property module's crops: old ones go, its results stay.
old "$WORK_DIR/property/c1/shots"; touch "$WORK_DIR/property/c1/results.json"
out="$(bash "$SCRIPTS/preflight.sh" issues)"
[ ! -d "$WORK_DIR/design/b1/shots" ] || { echo "  an old third sweep's shots kept"; FAILED=1; }
[ -d "$WORK_DIR/design/b2/shots" ] && [ -d "$WORK_DIR/design/b3/shots" ] || { echo "  the two newest sweeps' shots deleted"; FAILED=1; }
[ ! -d "$WORK_DIR/suite/.e2e/runs/issue-1-candidate" ] || { echo "  old raw run kept"; FAILED=1; }
[ -d "$WORK_DIR/suite/.e2e/runs/issue-2-candidate" ] || { echo "  fresh raw run deleted"; FAILED=1; }
[ -d "$WORK_DIR/suite/.e2e/runs/issue-4-candidate" ] || { echo "  an open problem's raw run deleted"; FAILED=1; }
[ -d "$WORK_DIR/suite/.e2e/runs/rerun-issue-3-c1-1200-1" ] && [ -d "$WORK_DIR/suite/.e2e/runs/feature-rename-c1-1300" ] || { echo "  a run by hand's or a feature run's raw run deleted"; FAILED=1; }
[ ! -d "$WORK_DIR/issues/1/report-a-c/media" ] || { echo "  delivered old media kept"; FAILED=1; }
[ -d "$WORK_DIR/issues/2/report-b-c/media" ] || { echo "  undelivered evidence deleted"; FAILED=1; }
[ -d "$WORK_DIR/regression/c7/report/media" ] || { echo "  an open problem's delivered report media deleted"; FAILED=1; }
[ ! -d "$WORK_DIR/security/c1/report/media" ] || { echo "  delivered old security media kept"; FAILED=1; }
[ ! -d "$WORK_DIR/design-checks/pr-812/b9/map" ] && [ ! -d "$WORK_DIR/design-checks/pr-812/b9/shots" ] || { echo "  an old pull request build's map or shots kept"; FAILED=1; }
[ -d "$WORK_DIR/design-checks/pr-813/b10/map" ] || { echo "  a fresh pull request build's map deleted"; FAILED=1; }
[ ! -d "$WORK_DIR/property/c1/shots" ] && [ -f "$WORK_DIR/property/c1/results.json" ] || { echo "  old property shots kept, or its results deleted"; FAILED=1; }
assert "sweep is logged" '.logs | map(select(test("retention: removed 7"))) | length == 1' "$out"
exit $FAILED
