#!/usr/bin/env bash
# board-write.sh --- set one single-select field on one board item, then read it back.
#
#   OWNER=codelisperer PROJECT=1 REPO=codelisperer/ouranos NUMBER=1245 \
#     FIELD=Status VALUE="In Progress" scripts/board-write.sh
#
# FIELD must be Status or Agent, and VALUE must be one of that field's options on the board.
# The issue or pull request is added to the board first if it is not on it. The script exits
# non-zero unless the value read back after the write equals VALUE, because a write that
# returns without error has not necessarily landed (AGENTS.md, "The board").
set -euo pipefail
: "${OWNER:?}" "${PROJECT:?}" "${REPO:?}" "${NUMBER:?}" "${FIELD:?}" "${VALUE:?}"

case "$FIELD" in Status|Agent) ;; *) echo "board-write: FIELD must be Status or Agent, got: $FIELD" >&2; exit 2;; esac
case "$NUMBER" in ''|*[!0-9]*) echo "board-write: NUMBER must be a number, got: $NUMBER" >&2; exit 2;; esac
case "$REPO" in "$OWNER"/*) ;; *) echo "board-write: REPO must belong to $OWNER, got: $REPO" >&2; exit 2;; esac

project=$(gh api graphql -f query='query($owner: String!, $number: Int!) {
  organization(login: $owner) { projectV2(number: $number) {
    id
    fields(first: 50) { nodes { ... on ProjectV2SingleSelectField { id name options { id name } } } } } } }' \
  -f owner="$OWNER" -F number="$PROJECT")
project_id=$(jq -r '.data.organization.projectV2.id' <<<"$project")
field_id=$(jq -r --arg f "$FIELD" '.data.organization.projectV2.fields.nodes[] | select(.name == $f) | .id' <<<"$project")
option_id=$(jq -r --arg f "$FIELD" --arg v "$VALUE" '.data.organization.projectV2.fields.nodes[] | select(.name == $f) | .options[] | select(.name == $v) | .id' <<<"$project")
if [ -z "$field_id" ] || [ -z "$option_id" ]; then
  echo "board-write: the board has no option \"$VALUE\" for field $FIELD. Its options are:" >&2
  jq -r --arg f "$FIELD" '.data.organization.projectV2.fields.nodes[] | select(.name == $f) | .options[].name' <<<"$project" >&2
  exit 2
fi

content=$(gh api graphql -f query='query($owner: String!, $name: String!, $number: Int!) {
  repository(owner: $owner, name: $name) { issueOrPullRequest(number: $number) {
    ... on Issue { id projectItems(first: 20) { nodes { id project { id } } } }
    ... on PullRequest { id projectItems(first: 20) { nodes { id project { id } } } } } } }' \
  -f owner="${REPO%%/*}" -f name="${REPO#*/}" -F number="$NUMBER")
content_id=$(jq -r '.data.repository.issueOrPullRequest.id // empty' <<<"$content")
[ -n "$content_id" ] || { echo "board-write: $REPO#$NUMBER does not exist" >&2; exit 2; }
item_id=$(jq -r --arg p "$project_id" '.data.repository.issueOrPullRequest.projectItems.nodes[] | select(.project.id == $p) | .id' <<<"$content")

if [ -z "$item_id" ]; then
  item_id=$(gh api graphql -f query='mutation($p: ID!, $c: ID!) { addProjectV2ItemById(input: {projectId: $p, contentId: $c}) { item { id } } }' \
    -f p="$project_id" -f c="$content_id" --jq '.data.addProjectV2ItemById.item.id')
  echo "board-write: added $REPO#$NUMBER to the board"
fi

gh api graphql -f query='mutation($p: ID!, $i: ID!, $f: ID!, $o: String!) {
  updateProjectV2ItemFieldValue(input: {projectId: $p, itemId: $i, fieldId: $f, value: {singleSelectOptionId: $o}}) { projectV2Item { id } } }' \
  -f p="$project_id" -f i="$item_id" -f f="$field_id" -f o="$option_id" > /dev/null

readback=$(gh api graphql -f query='query($i: ID!, $f: String!) { node(id: $i) { ... on ProjectV2Item {
  fieldValueByName(name: $f) { ... on ProjectV2ItemFieldSingleSelectValue { name } } } } }' \
  -f i="$item_id" -f f="$FIELD" --jq '.data.node.fieldValueByName.name')
if [ "$readback" != "$VALUE" ]; then
  echo "board-write: wrote $FIELD=\"$VALUE\" on $REPO#$NUMBER but read back \"$readback\"" >&2
  exit 1
fi
echo "board-write: $REPO#$NUMBER $FIELD = \"$readback\" (read back after the write)"
