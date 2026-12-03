#!/usr/bin/env bash
# dispatch-verify.sh --- start a verify run on one branch of codelisperer/ouranos.
#
#   REF=train/94 scripts/dispatch-verify.sh
#
# A train whose members change check counts needs a dispatched run, because a pull_request
# run reports a merge-ref SHA that is not in the repository (AGENTS.md, "Evidence"). The cloud
# PM session cannot dispatch workflows itself. Only verify.yml, and only branches named
# train/* or work/*, are accepted.
set -euo pipefail
: "${REF:?}"
case "$REF" in train/*|work/*) ;; *) echo "dispatch-verify: REF must start with train/ or work/, got: $REF" >&2; exit 2;; esac
case "$REF" in *[!A-Za-z0-9._/-]*) echo "dispatch-verify: REF has a character that is not allowed: $REF" >&2; exit 2;; esac
gh api "repos/codelisperer/ouranos/branches/$REF" --jq '"dispatch-verify: \(.name) is at \(.commit.sha)"'
gh api -X POST repos/codelisperer/ouranos/actions/workflows/verify.yml/dispatches -f ref="$REF"
echo "dispatch-verify: dispatched verify.yml on $REF"
