#!/usr/bin/env bash
# board-read.sh --- write a JSON snapshot of one organization's Projects board.
#
#   OWNER=codelisperer PROJECT=1 scripts/board-read.sh > board/codelisperer-1.json
#
# Only items whose repository is public are written, because this repository is public.
# Draft items, which belong to no repository, are left out for the same reason.
# GH_TOKEN must be able to read the project and the repositories its items come from.
set -euo pipefail
: "${OWNER:?}" "${PROJECT:?}"

query='query($owner: String!, $number: Int!, $cursor: String) {
  organization(login: $owner) {
    projectV2(number: $number) {
      items(first: 100, after: $cursor) {
        pageInfo { hasNextPage endCursor }
        nodes {
          content {
            __typename
            ... on Issue { number title state url repository { nameWithOwner isPrivate } }
            ... on PullRequest { number title state url repository { nameWithOwner isPrivate } }
          }
          fieldValues(first: 30) {
            nodes {
              ... on ProjectV2ItemFieldSingleSelectValue {
                name
                field { ... on ProjectV2SingleSelectField { name } }
              }
            }
          }
        }
      }
    }
  }
}'

pages=$(mktemp)
cursor=""
while :; do
  if [ -n "$cursor" ]; then
    page=$(gh api graphql -f query="$query" -f owner="$OWNER" -F number="$PROJECT" -f cursor="$cursor")
  else
    page=$(gh api graphql -f query="$query" -f owner="$OWNER" -F number="$PROJECT")
  fi
  printf '%s\n' "$page" | jq -c '.data.organization.projectV2.items.nodes[]' >> "$pages"
  [ "$(printf '%s' "$page" | jq -r '.data.organization.projectV2.items.pageInfo.hasNextPage')" = true ] || break
  cursor=$(printf '%s' "$page" | jq -r '.data.organization.projectV2.items.pageInfo.endCursor')
done

jq -s '
  [ .[]
    | select(.content != null and .content.repository != null)
    | select(.content.repository.isPrivate == false)
    | (reduce (.fieldValues.nodes[] | select(.field.name != null)) as $v ({}; .[$v.field.name] = $v.name)) as $f
    | { repo: .content.repository.nameWithOwner,
        number: .content.number,
        kind: (if .content.__typename == "PullRequest" then "pr" else "issue" end),
        state: .content.state,
        title: .content.title,
        status: ($f.Status // null),
        agent: ($f.Agent // null) } ]
  | sort_by(.repo, .number)' "$pages"
rm -f "$pages"
