# Contributing to Propositi

All changes reach `main` through a pull request.

1. **Branch from the latest `main`.** Name the branch `<type>(<scope>)/<kebab-description>`, for example `fix(schedule)/respect-end-date`. Quote the name in shell commands because it contains parentheses.
2. **Use conventional titles.** Write each commit message subject and the PR title as `<type>(<scope>): <description>`, for example `fix(schedule): respect the habit end date`. Use one of `feat`, `fix`, `refactor`, `perf`, `docs`, `test`, `build`, `ci`, `chore`, or `revert`.
3. **Open a draft PR first.** Keep it focused on one change. Explain why the change is needed in the description.
4. **Verify before requesting review.** Follow the [testing conventions in AGENTS.md](AGENTS.md#build-and-verify), including extending existing table-driven tests for related cases. Wait for all CI checks to pass before marking the PR ready and requesting review.
