#!/usr/bin/env bash
# Unit tests for ../check_release.sh
# run: bash actions/check_branch_and_release_type/tests/check_release.test.sh
# Auto-run in CI by .github/workflows/test-scripts.yaml (actions/**/tests/*.sh).
set -uo pipefail
SCRIPT="$(cd "$(dirname "$0")/.." && pwd)/check_release.sh"
OUT="$(mktemp)"
trap 'rm -f "$OUT"' EXIT
fail=0

# Runs the script the way the composite step does: GitHub Actions executes `shell: bash` steps
# as `bash --noprofile --norc -eo pipefail {0}`, and the step body is `bash "<script>"`.
run_step() {
  bash --noprofile --norc -eo pipefail -c 'bash "$1"' _ "$SCRIPT"
}

# check: desc  REF_NAME  DEFAULT_BRANCH  RELEASE_TYPE  FORCE_RELEASE  expected
# expected = "IS_RELEASE NOT_SNAPSHOT BRANCH_ALLOWED"
check() {
  local desc="$1" ref="$2" default="$3" type="$4" force="$5" exp="$6" got
  : > "$OUT"
  if ! GITHUB_OUTPUT="$OUT" GITHUB_REF_NAME="$ref" DEFAULT_BRANCH="$default" \
       RELEASE_TYPE="$type" FORCE_RELEASE="$force" run_step >/dev/null 2>&1; then
    echo "FAIL - $desc: script exited non-zero"; fail=1; return
  fi
  got="$(grep '^IS_RELEASE=' "$OUT" | cut -d= -f2) $(grep '^NOT_SNAPSHOT=' "$OUT" | cut -d= -f2) $(grep '^BRANCH_ALLOWED=' "$OUT" | cut -d= -f2)"
  if [ "$got" = "$exp" ]; then echo "ok   - $desc"; else echo "FAIL - $desc: expected '$exp' got '$got'"; fail=1; fi
}

# Branches that allow a release
check "default branch main"            "main"                    "main"   Patch branch "true true true"
check "default branch master"          "master"                  "master" Minor branch "true true true"
check "release-yyyy-Q4"                "release-2026-Q4"         "main"   Minor branch "true true true"
check "release-yyyy-q1"                "release-2027-q1"         "main"   Major branch "true true true"
check "release-yyyy-H1"                "release-2027-H1"         "main"   Patch branch "true true true"
check "release-yyyy-h2"                "release-2027-h2"         "main"   Patch branch "true true true"
check "release branch, empty default"  "release-2026-Q4"         ""       Patch branch "true true true"

# Branches that do not allow a release
check "feature branch"                 "feature/foo"             "main"   Patch branch "false false false"
check "main when default is master"    "main"                    "master" Patch branch "false false false"
check "releasetest"                    "releasetest"             "main"   Patch branch "false false false"
check "release_foo"                    "release_foo"             "main"   Patch branch "false false false"
check "release-anything"               "release-anything"        "main"   Patch branch "false false false"
check "release (bare)"                 "release"                 "main"   Patch branch "false false false"
check "release- (trailing dash)"       "release-"                "main"   Patch branch "false false false"
check "suffix after period"            "release-2026-Q4-hotfix"  "main"   Patch branch "false false false"
check "prefix before release"          "x-release-2026-Q4"       "main"   Patch branch "false false false"
check "path prefix"                    "foo/release-2026-Q4"     "main"   Patch branch "false false false"
check "period 0"                       "release-2026-Q0"         "main"   Patch branch "false false false"
check "period 5"                       "release-2026-Q5"         "main"   Patch branch "false false false"
check "two-digit period"               "release-2026-Q10"        "main"   Patch branch "false false false"
check "unknown period letter"          "release-2026-M1"         "main"   Patch branch "false false false"
check "three-digit year"               "release-202-Q1"          "main"   Patch branch "false false false"
check "five-digit year"                "release-20261-Q1"        "main"   Patch branch "false false false"
check "missing period"                 "release-2026"            "main"   Patch branch "false false false"
check "uppercase RELEASE"              "RELEASE-2026-Q1"         "main"   Patch branch "false false false"
check "embedded newline"               "$(printf 'release-2026-Q1\nx')" "main" Patch branch "false false false"
check "empty ref and empty default"    ""                        ""       Patch branch "false false false"
check "empty ref"                      ""                        "main"   Patch branch "false false false"
check "empty default, ref main"        "main"                    ""       Patch branch "false false false"

# Release type
check "Snapshot on release branch"     "release-2026-Q4"         "main"   Snapshot branch "false false true"
check "Snapshot on feature branch"     "feature/foo"             "main"   Snapshot branch "false false false"
check "lowercase patch"                "main"                    "main"   patch    branch "true true true"
check "uppercase PATCH"                "main"                    "main"   PATCH    branch "true true true"
check "mixed-case mAjOr"               "release-2026-Q4"         "main"   mAjOr    branch "true true true"
check "lowercase snapshot"             "release-2026-Q4"         "main"   snapshot branch "false false true"
check "unknown release type"           "main"                    "main"   Release  branch "false false true"
check "release type with whitespace"   "main"                    "main"   " Patch" branch "false false true"

# force_release
check "force yes on allowed branch"    "main"                    "main"   Patch    yes "true true true"
check "force yes on feature branch"    "feature/foo"             "main"   Patch    yes "true false false"
check "force yes with Snapshot"        "feature/foo"             "main"   Snapshot yes "true false false"
check "force no on allowed branch"     "main"                    "main"   Patch    no  "false true true"
check "unrecognised force_release"     "main"                    "main"   Patch    ""  "false true true"
check "force_release Yes"              "feature/foo"             "main"   Patch    Yes "true false false"
check "force_release NO"               "main"                    "main"   Patch    NO  "false true true"
check "force_release BRANCH"           "main"                    "main"   Patch    BRANCH "true true true"

# GITHUB_OUTPUT is required
if GITHUB_REF_NAME=main DEFAULT_BRANCH=main RELEASE_TYPE=Patch FORCE_RELEASE=branch \
   env -u GITHUB_OUTPUT bash --noprofile --norc -eo pipefail -c 'bash "$1"' _ "$SCRIPT" >/dev/null 2>&1; then
  echo "FAIL - missing GITHUB_OUTPUT: expected non-zero exit"; fail=1
else
  echo "ok   - missing GITHUB_OUTPUT fails"
fi

echo ""
if [ "$fail" -eq 0 ]; then echo "check_release.test.sh: ALL PASS"; else echo "check_release.test.sh: FAILURES"; fi
exit "$fail"
