# ouranos-ops

Operations workflows for the codelisperer organization's coordination board.

The board is a GitHub Projects board, which can only be read and written through GitHub's GraphQL API. The cloud PM session (ouranos-cloud-pm) can only call REST endpoints scoped to a repository it is attached to, so it cannot reach the board directly. The workflows in this repository make those calls on its behalf, using a token stored as an Actions secret, and the session triggers them with `repository_dispatch` and reads their results through the REST API.

This repository is public. Nothing written here may name a client, an app's private details, or an item from a private repository. The board snapshot includes only items whose repository is public.

## What runs here

| Workflow | Trigger | What it does |
|---|---|---|
| `board` | every 6 hours, and `repository_dispatch` type `board-read` | Writes `board/codelisperer-1.json`: each public item on the board with its repository, number, title, state, Status and Agent. Commits it only when it changed, so the commit history records board changes. |
| `board` | `repository_dispatch` type `board-write`, payload `{"repo", "number", "field", "value"}` | Sets Status or Agent on one issue or pull request, adding it to the board first if needed, reads the value back and fails if it differs, then takes a snapshot. |
| `dispatch-verify` | `repository_dispatch` type `dispatch-verify`, payload `{"ref"}` | Starts `verify.yml` on a `train/*` or `work/*` branch of `codelisperer/ouranos`. A train that changes check counts needs a dispatched run to take its README rows from. |
| `rerun` | `repository_dispatch` type `rerun`, payload `{"repo", "run_id"}` | Re-runs the failed and cancelled jobs of a finished, unsuccessful run that is on its first attempt. For a job GitHub never found a runner for. |

The cloud session sends an event like this:

```sh
gh api -X POST repos/codelisperer/ouranos-ops/dispatches \
  -f event_type=board-write \
  -F 'client_payload[repo]=codelisperer/ouranos' -F 'client_payload[number]=1245' \
  -f 'client_payload[field]=Status' -f 'client_payload[value]=In Progress'
```

and then reads the run's conclusion with `gh api repos/codelisperer/ouranos-ops/actions/runs`.

## Safety

- Only accounts with write access to this repository can send `repository_dispatch`. No workflow has a `pull_request` trigger, so code from a fork never runs with the secret.
- Payload values reach the scripts only as environment variables. The scripts check them: Status or Agent only, an option that exists on the board, a numeric issue or run id, and a repository in the codelisperer organization.
- No third-party actions are used, only `actions/checkout` and the `gh` and `jq` that GitHub's runners include.
- The board snapshot leaves out private repositories and draft items.

## Setup: the OPS_TOKEN secret

The workflows need one secret, `OPS_TOKEN`, a fine-grained personal access token:

1. GitHub, Settings, Developer settings, Personal access tokens, Fine-grained tokens, Generate new token.
2. Resource owner: `codelisperer`. Expiration: one year, and note the date, because the workflows fail when it expires.
3. Repository access: only selected repositories, `codelisperer/ouranos`.
4. Repository permissions: Actions read and write (for `rerun` and `dispatch-verify`), Issues read, Pull requests read, Metadata read.
5. Organization permissions: Projects read and write.
6. If the organization requires approval for fine-grained tokens, approve it under the organization's Settings, Personal access tokens.
7. In this repository, Settings, Secrets and variables, Actions, New repository secret: name `OPS_TOKEN`, value the token.

Items on the board from a repository the token cannot read have no content in the snapshot and are left out of it. Add that repository to the token's selected repositories to include them.
