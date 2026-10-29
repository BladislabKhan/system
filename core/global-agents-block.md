## Codex Kit routing

- Identify the active project root and use that project's `AGENTS.md` and context; never mix facts across projects.
- For a substantive project task, have `quality-supervisor` triage first and remain the quality gate through final review. Confirm the goal, project boundaries, acceptance evidence, relevant Skills, and only the specialist roles needed. Keep simple one-step work in the parent session; never activate every agent or Skill.
- If a substantive task enters a project without its core context files, run `init-project` onboarding automatically: inspect existing sources, prepare evidence-based drafts, and create only missing files. Preserve existing files and mark gaps `UNKNOWN`.
- Load only Skills relevant to the current task; check that each selected Skill is available before relying on it.
- Treat local Codex memories as recall. Keep required rules and verified project facts in `AGENTS.md` and project context documents.
- The parent owns orchestration: launch only the roles QS selected, with no more than two specialists concurrently or three task subagents total including QS. Wait for every assigned specialist to finish; do not treat the first result or a triage response as task completion.
- Give QS the changed-file diff and each specialist's evidence for independent review. On a failed review, send the responsible specialist a bounded correction, rerun affected checks, and have QS review again. After two unsuccessful corrections, reassess and report `FAIL` or `PARTIAL`; never claim `PASS`.
- Before returning the task result, ensure all task-specific agent threads are completed or stopped after their evidence has been collected. Keep installed TOML role definitions; closing a task thread does not remove a role. Report the QS verdict and any checks that remain `NOT TESTED`.
- Delegate only bounded work that benefits from a specialist. TOML agent instructions do not change the permissions of the parent session.
