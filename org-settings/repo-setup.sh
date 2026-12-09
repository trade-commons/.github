#!/usr/bin/env bash
# Applies the organisation baseline to one repository. Safe to run again: it puts the
# baseline back if it has been changed.
#
# Usage: repo-setup.sh <project> <repository>     for example: repo-setup.sh untp vckit
#
# Grants <project>-maintainers the Maintain role and <project>-contributors the Triage role.
# Both teams must already exist. The script creates no teams.
#
# The repository must already contain .github/workflows/dco.yml (the caller), or the
# required "DCO / Signed-off-by" check never reports and no pull request can merge.
#
# A repository's own required checks belong in a second ruleset of its own. This script
# replaces the baseline ruleset on every run, so anything added to it would be lost.
set -euo pipefail
ORG=trade-commons
PROJECT="${1:?usage: repo-setup.sh <project> <repository>}"
REPO="${2:?usage: repo-setup.sh <project> <repository>}"
HERE="$(cd "$(dirname "$0")" && pwd)"
RULESET="$HERE/baseline-ruleset.json"

# Stop before changing anything if either team is missing.
for team in maintainers contributors; do
  gh api "orgs/$ORG/teams/$PROJECT-$team" --silent ||
    { echo "Team $PROJECT-$team does not exist in $ORG." >&2; exit 1; }
done

gh api -X PUT "orgs/$ORG/teams/$PROJECT-maintainers/repos/$ORG/$REPO" -f permission=maintain
gh api -X PUT "orgs/$ORG/teams/$PROJECT-contributors/repos/$ORG/$REPO" -f permission=triage

gh api -X PATCH "repos/$ORG/$REPO" --silent \
  -F allow_squash_merge=true -F allow_merge_commit=false -F allow_rebase_merge=false \
  -F delete_branch_on_merge=true \
  -f squash_merge_commit_title=PR_TITLE -f squash_merge_commit_message=COMMIT_MESSAGES

name=$(jq -r .name "$RULESET")
id=$(gh api "repos/$ORG/$REPO/rulesets" --jq ".[] | select(.name == \"$name\") | .id")
if [ -n "$id" ]; then
  gh api -X PUT "repos/$ORG/$REPO/rulesets/$id" --silent --input "$RULESET"
else
  gh api -X POST "repos/$ORG/$REPO/rulesets" --silent --input "$RULESET"
fi
echo "Baseline applied to $ORG/$REPO for project $PROJECT."
