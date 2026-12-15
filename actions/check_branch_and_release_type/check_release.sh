#!/usr/bin/env bash
# Decides whether a workflow run may cut a real (non-Snapshot) release. Called by action.yaml;
# unit-tested by tests/check_release.test.sh. Failing the step on a disallowed combination is
# left to the action.yaml steps that follow this one.
#
# Release branches: a release (Major/Minor/Patch) may only be cut from
#   - the repository's default branch, or
#   - release-yyyy-<period>, where <period> is Q1-Q4 or H1-H4 (case-insensitive letter),
#     e.g. release-2026-Q4, release-2027-h1.
# The pattern is anchored: release-anything, releasetest, release-2026-Q4-hotfix are rejected.
#
# Inputs (env):
#   GITHUB_REF_NAME  branch name (runner-provided)
#   DEFAULT_BRANCH   github.event.repository.default_branch
#   RELEASE_TYPE     Snapshot, Patch, Minor or Major (case-insensitive)
#   FORCE_RELEASE    'yes' forces a release, 'no' forces no release, 'branch' decides from
#                    RELEASE_TYPE and the branch (case-insensitive)
#   GITHUB_OUTPUT    file the step outputs are appended to
#
# Outputs (true/false):
#   IS_RELEASE      a release should be created
#   NOT_SNAPSHOT    RELEASE_TYPE is Major/Minor/Patch and the branch allows a release
#   BRANCH_ALLOWED  the branch allows a release, regardless of RELEASE_TYPE
set -euo pipefail
export LC_ALL=C   # make [0-9] match ASCII digits only

RELEASE_BRANCH_PATTERN='^release-[0-9]{4}-[qQhH][1-4]$'

REF_NAME="${GITHUB_REF_NAME:-}"
DEFAULT_BRANCH="${DEFAULT_BRANCH:-}"
RELEASE_TYPE="${RELEASE_TYPE:-}"
FORCE_RELEASE="${FORCE_RELEASE:-}"
: "${GITHUB_OUTPUT:?GITHUB_OUTPUT must be set}"

# A missing event payload gives an empty default branch, which must not match an empty ref.
if [[ -n "$DEFAULT_BRANCH" && "$REF_NAME" == "$DEFAULT_BRANCH" ]]; then
  BRANCH_ALLOWED=true
elif [[ "$REF_NAME" =~ $RELEASE_BRANCH_PATTERN ]]; then
  BRANCH_ALLOWED=true
else
  BRANCH_ALLOWED=false
fi

# RELEASE_TYPE and FORCE_RELEASE are matched case-insensitively, the same way GitHub expressions
# compare strings (the fail steps in action.yaml use expressions). Callers rely on this: scheduled
# publish-all-operators runs in uid2-operator pass release_type 'patch'.
RELEASE_TYPE_LC=$(printf '%s' "$RELEASE_TYPE" | tr '[:upper:]' '[:lower:]')
FORCE_RELEASE_LC=$(printf '%s' "$FORCE_RELEASE" | tr '[:upper:]' '[:lower:]')

case "$RELEASE_TYPE_LC" in
  major|minor|patch) NOT_SNAPSHOT=$BRANCH_ALLOWED ;;
  *)                 NOT_SNAPSHOT=false ;;
esac

case "$FORCE_RELEASE_LC" in
  yes)    IS_RELEASE=true ;;
  branch) IS_RELEASE=$NOT_SNAPSHOT ;;
  *)      IS_RELEASE=false ;;   # 'no' or unrecognised
esac

echo "Branch ${REF_NAME} allows release: ${BRANCH_ALLOWED}"
echo "Setting IS_RELEASE to ${IS_RELEASE}"
{
  echo "IS_RELEASE=${IS_RELEASE}"
  echo "NOT_SNAPSHOT=${NOT_SNAPSHOT}"
  echo "BRANCH_ALLOWED=${BRANCH_ALLOWED}"
} >> "$GITHUB_OUTPUT"
