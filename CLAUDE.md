
# CarCare — Project Instructions

## Context
- Flutter/Dart, Android/iOS, Firebase, Supabase.
- Approved PRDs are the source of truth.
- Follow existing architecture and feature ownership.

## Efficiency
- Use Graphify when available and current; verify against source code.
- Read only relevant files, symbols, and PRD sections.
- Avoid full repository scans, repeated reads, and unnecessary agents.
- Ignore generated files, assets, PDFs, and fixtures unless required.
- Keep responses concise.

## Engineering
- Make minimal, complete, maintainable changes.
- Reuse existing code and fix root causes.
- Preserve existing functionality and unrelated work.
- Avoid duplication and overengineering.
- Do not introduce dependencies or major architectural changes without approval.

## Security
- Protect credentials, user data, and ownership boundaries.
- Never weaken authentication, authorization, or security rules.
- No production deployments or destructive operations without approval.

## Testing
- Scale verification according to change scope and risk.
- Run targeted tests and relevant static analysis.
- Add meaningful tests for new behavior and bug fixes.
- Never weaken tests merely to make them pass.
- Run full regression tests before major releases.
- Report actual results and unverified behavior.

## Workflow
- Work autonomously within the requested scope.
- Ask only about material ambiguities, conflicts, or restricted actions.
- Never invent requirements or silently change approved behavior.
- Review the final diff and verify acceptance criteria.
- Stop when the requested task is complete.

## Permissions
- No commit, push, merge, force-push, or release without explicit approval.
- Never discard existing changes or delete branches without approval.

## Reporting
- Summarize changes, verification, assumptions, and remaining risks.
- Never claim unverified success.
- Suggest unrelated improvements separately.


## Graphify
- Use the existing AST-only graph for code navigation.
- For development tasks, consult the existing `graphify-out/` graph before exploring the codebase.
- Use it to identify relevant files, architecture, and dependencies.
- Verify graph findings against source code.
- Inform the user if the graph is outdated.
- Never rebuild or update the graph without the user's approval.
- Once approved, update only when needed using `graphify update .`.
- Preserve existing exclusions.
- Never launch AI-based graph analysis without approval.
- Read PRDs, security rules, and SQL directly when needed.