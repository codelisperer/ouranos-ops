# ouranos-ops

Operations workflows for the codelisperer organization's coordination board.

The board is a GitHub Projects board, which can only be read and written through GitHub's GraphQL API. The cloud PM session (ouranos-cloud-pm) can only call REST endpoints scoped to a repository it is attached to, so it cannot reach the board directly. The workflows in this repository make those calls on its behalf, using a token stored as an Actions secret, and the session triggers them with `repository_dispatch` and reads their results through the REST API.

This repository is public. Nothing written here may name a client, an app's private details, or an item from a private repository. The board snapshot includes only items whose repository is public.
