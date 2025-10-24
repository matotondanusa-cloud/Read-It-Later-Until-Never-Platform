# Read-It-Later-Until-Never-Platform

Curates articles into a majestically ignored queue.

This project contains two Clarity smart contracts built with Clarinet:

- infinite-deferral-pipeline: A per-user reading queue where items can be added, deferred to “tomorrow”, marked as read, and listed. Includes admin-controlled batch deferral to simulate endlessly postponing reading.
- quote-highlighter-without-context: A minimal quote vault that stores punchlines without their setup. Users can add, tag, upvote, and retrieve quotes; it intentionally avoids full context.

Both contracts are self-contained with no cross-contract calls or traits, keeping the implementation simple and clean.

## Features

### infinite-deferral-pipeline
- Add a reading item with optional note and due date
- Defer an item to the next day (tomorrow)
- Mark items as read or delete them
- List pending items and recently completed items
- Admin-only batch deferral utility

### quote-highlighter-without-context
- Add a quote (text-only) with optional tags
- Edit or delete your own quotes
- Upvote any quote; retrieve top quotes by score
- Filter by tag or by author

## Project structure

This repository is initialized by Clarinet. Key files:

- Clarinet.toml
- package.json
- settings/
- .vscode/

Contracts live under contracts/ but are added only on the development branch as part of the normal workflow.

## Branching strategy

- main: Initialization and documentation only. No contracts here.
- development: Active development, including contracts and changes tested with Clarinet.

## Developer workflow

1) Tooling
- Clarinet 3.x
- Node.js (for Clarinet helper scripts)
- Git and GitHub CLI (gh)

2) Quick start
- Clone the repository
- Switch to development for contract work
- Create contracts with Clarinet and run clarinet check frequently

3) Commands
- clarinet check: Validate Clarity syntax and project config
- clarinet contract new <name>: Scaffold a new contract

4) Testing
- You can add tests in tests/ and run them via Clarinet’s testing utilities (e.g., Clarinet’s JS/TS harness)

## Concept mapping

- Read-It-Later-Until-Never-Platform: Simulates the classic “I’ll read it tomorrow” loop with explicit affordances for deferral.
- quote-highlighter-without-context: Encourages saving punchy quotes without maintaining their full context, by design.

## Security notes

- No tokens or payments are handled here; contracts are for demonstration and education.
- Access control is minimal and scoped to the tx-sender for user-owned data, plus a designated admin where necessary.

## Roadmap

- Add pagination to listing endpoints
- Optional expiration cleanup for stale items
- Expand quote search (by partial text)

## License

MIT
