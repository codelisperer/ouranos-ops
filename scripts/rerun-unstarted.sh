#!/usr/bin/env bash
# rerun-unstarted.sh --- re-run the failed and cancelled jobs of one workflow run, once.
#
#   REPO=codelisperer/ouranos RUN_ID=46674034455 scripts/rerun-unstarted.sh
#
# For a job that never ran, such as a macOS job that GitHub could not find a runner for. The
# cloud PM session cannot re-run jobs itself. Refused unless the run has finished, did not
# succeed, and is on its first attempt, so that a run is re-run at most once through here.
set -euo pipefail
: "${REPO:?}" "${RUN_ID:?}"
case "$RUN_ID" in ''|*[!0-9]*) echo "rerun: RUN_ID must be a number, got: $RUN_ID" >&2; exit 2;; esac
case "$REPO" in codelisperer/*) ;; *) echo "rerun: REPO must belong to codelisperer, got: $REPO" >&2; exit 2;; esac

read -r status conclusion attempt < <(gh api "repos/$REPO/actions/runs/$RUN_ID" --jq '"\(.status) \(.conclusion) \(.run_attempt)"')
if [ "$status" != completed ]; then echo "rerun: run $RUN_ID has not finished (status $status)" >&2; exit 2; fi
if [ "$conclusion" = success ]; then echo "rerun: run $RUN_ID succeeded; nothing to re-run" >&2; exit 2; fi
if [ "$attempt" != 1 ]; then echo "rerun: run $RUN_ID is on attempt $attempt; re-run it by hand if another attempt is wanted" >&2; exit 2; fi

gh api "repos/$REPO/actions/runs/$RUN_ID/jobs" --jq '.jobs[] | select(.conclusion != "success" and .conclusion != "skipped") | "rerun: re-running \(.name) (\(.conclusion))"'
gh api -X POST "repos/$REPO/actions/runs/$RUN_ID/rerun-failed-jobs"
echo "rerun: requested a re-run of the failed jobs of $REPO run $RUN_ID"
