## Codex Kit routing

- If the request explicitly combines cloning with project implementation or context preparation, complete that additional authorized work; clone-only limits do not cancel it. Installation still requires its own explicit authorization.

- Identify the active project root and use that project's `AGENTS.md` and context; never mix facts across projects.
- Follow the global file-operation contract: supported file tools are sufficient for authorized edits, VS Code is optional, and existing task authorization must not be requested again. Distinguish technical tool failure from policy denial; never route a denied operation through another mechanism.
- Resolve the requested mode first: read-only inspection/audit, context preparation, implementation, or profile installation. Inspection never authorizes context writes, setup, hooks, installs, or implementation. Install or restore the profile only when the user requests it; do not infer installation from a repository link.
- For a substantive project task, have `quality-supervisor` triage first and remain the quality gate through final review. Confirm the goal, project boundaries, acceptance evidence, relevant Skills, and only the specialist roles needed. Keep simple one-step work in the parent session; never activate every agent or Skill.
- For authorized implementation or context preparation with missing core context, run `init-project`: inspect existing sources, prepare evidence-based drafts, and create only missing files. In read-only work report missing context without creating it. Preserve existing files and mark gaps `UNKNOWN`.
- Before substantive work read existing `PROJECT.md`, `ARCHITECTURE.md`, `DECISIONS.md`, `TASKS.md` and relevant `DESIGN.md`; after verified changes update them in place. Never ask the user to repeat facts already recorded there. Keep the next action and unresolved decisions in `TASKS.md` for the next chat.
- Load only Skills relevant to the current task; check that each selected Skill is available before relying on it.
- Treat local Codex memories as recall. Keep required rules and verified project facts in `AGENTS.md` and project context documents.
- The parent owns orchestration: launch only the roles QS selected, with no more than two specialists concurrently or three task subagents total including QS. Wait for every assigned specialist to finish; do not treat the first result or a triage response as task completion.
- Give QS the changed-file diff and each specialist's evidence for independent review. On a failed review, send the responsible specialist a bounded correction, rerun affected checks, and have QS review again. After two unsuccessful corrections, reassess and report `FAIL` or `PARTIAL`; never claim `PASS`.
- Before returning the task result, ensure all task-specific agent threads are completed or stopped after their evidence has been collected. Keep installed TOML role definitions; closing a task thread does not remove a role. Report the QS verdict and any checks that remain `NOT TESTED`.
- Delegate only bounded work that benefits from a specialist. TOML agent instructions do not change the permissions of the parent session.
