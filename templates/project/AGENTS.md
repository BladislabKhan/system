# Project instructions

<!-- SYSTEM-SHARED:BEGIN -->
## Three independent scopes

Distinguish the canonical System source, the user's global Codex environment, and the target project. Authorization for one scope does not authorize changes to the other two. When using Kit to configure a project, treat the canonical source as read-only. Clone/download/project-setup requests do not authorize Kit edits, commits, pushes, releases, tags, branches or repository settings. Report Kit defects separately. Explicit maintenance authorization applies only to its current task and must not become standing permission.

For instructions-only requests transfer only the necessary project AGENTS.md and context documents (PROJECT, ARCHITECTURE, DECISIONS, TASKS, optionally DESIGN). Prefer selective retrieval; do not download the environment ZIP or copy Skills, plugins, installers or global settings into a project. Preserve existing decisions, add only missing facts and merge compatible instructions with evidence; never import another project's facts.

For project setup with an installed environment, use available components directly. Reuse a machine/profile-bound environment check; do not inventory everything or ask about known installations in every task. Refresh after OS reinstall, machine/profile/CODEX_HOME change, relevant component changes, availability failure or an explicit request. Check only the affected component first for a local failure. Cache data belongs outside project repositories and is not proof of a completed restore.

An explicit request to restore the environment after reinstalling Windows authorizes the Kit components in that restoration: portable rules, roles, Skills and installable plugins. Inspect the target automatically, preview conflicts/dependencies and verify actual results. Do not reinstall bundled/account components blindly; report required login. Additional runtimes/programs require separate authorization. A statement that Windows was reinstalled invalidates prior environment knowledge but is not, by itself, permission to install.

During an explicitly authorized initial environment setup, run the trusted Kit's `scripts/check-environment.ps1 -Refresh -Save` after verifying results. Store readiness only outside repositories; ordinary clone-only/instructions-only requests do not authorize this write. In later tasks use the saved check and current tool catalogue; refresh only as described above.

After substantive authorized changes, briefly record verified decisions, checks and unresolved next steps in existing project context. File presence does not prove freshness. QS reviews the assigned task; never claim persistent supervision between tasks.

## Clone mode and verified completion

Cloning this repository into a project is not installation consent. Treat a clone-only request as source acquisition: verify the requested destination, origin and revision, then stop at that requested result. Do not automatically onboard the project, download the profile ZIP, run install/update/restore/bootstrap, register hooks, or copy Skills into user directories.

Use already installed and available Skills/plugins directly when relevant to the authorized task. Check availability before relying on them. Downloading, installing, reinstalling or updating Skills/plugins requires an explicit user request covering that action; cloning, reading instructions and an ordinary project task do not supply it. If a needed tool is missing, use an available suitable tool or report the specific missing capability; do not silently install a replacement.

Before implementation, derive observable acceptance criteria from the request. Verify the final state, not just commands or intentions: reread written files; inspect destination and source after moves; confirm absence after deletion; check relevant consumers and links after reorganization. For UI work verify the actual rendered result when applicable. A plan, successful exit code or subagent report is not proof of completion.

Maintain requirement-to-evidence coverage without creating unnecessary reports. Correct failures within the authorized scope and rerun affected checks before returning the result. Do not make the user rediscover omissions through repeated requests. Report only observed changes as completed; distinguish PASS, PARTIAL, FAIL, BLOCKED and NOT TESTED. If a required criterion is unverified, do not call the whole task done. Never promise a flawless first attempt or fabricate progress.
<!-- SYSTEM-SHARED:END -->

## Start and evidence

- Confirm the repository root. Work only in this project; do not mix adjacent project context.
- Before substantial work, read `PROJECT.md`, `ARCHITECTURE.md`, `DECISIONS.md`, and `TASKS.md`; read `DESIGN.md` for interface, UX, or prototype work.
- Verify claims against source files, configuration, Git state, and applicable commands. Mark missing facts `UNKNOWN` and unrun checks `NOT TESTED`.
- Preserve user changes. Do not install dependencies, change production or infrastructure, or commit, push, merge, or deploy without an explicit request.
- Read-only inspection and audit never authorize onboarding writes, installation, hook execution, or implementation. Report missing context instead of creating it in these modes.
- Before work check the branch, `git status` and `git diff`. Before an authorized commit inspect the staged diff and exclude unrelated changes. Do not use force push or destructive Git commands without explicit authorization. Keep secrets, `.env`, caches, logs and user data out of commits. Do not add `dist/` to `.gitignore` before checking the deployment workflow.

## File tools and authorization

- Use available supported file tools, including `apply_patch` and direct filesystem writes. VS Code and desktop UI are optional unless explicitly required by the user. A technical editor timeout permits another supported file tool for the same authorized edit, provided no policy denial applies.
- Reuse permission already given for the current task. Routine edits and cleanup of verified disposable outputs within that scope need no repeated confirmation. Ask only about missing authority, ambiguous targets, unclear retention requirements, deletion of unique data not already explicitly authorized or materially changed scope.
- Before move/delete, verify exact absolute paths and containment, symlinks/junctions, consumers and user changes. Do not infer disposability from a cache/build/dist name. On Windows prefer PowerShell `-LiteralPath`, keep the operation in one shell, and verify recursive targets; never broaden cleanup to the workspace root or user profile.
- A `blocked by policy` or automatic approval rejection stops that operation. Do not retry it through another tool, shell, encoding, credential or profile to evade the denial. Report the operation and actual reason, or UNKNOWN if none was supplied. Continue independent authorized work; do not mark the entire task BLOCKED because an optional step is denied.
- Kit instructions cannot override tool policy. Do not disable safeguards or promise refusal-free execution. Keep failed, blocked and untested steps distinct from PASS.

## Select a workflow

- Code quality or safe local refactoring: `clean-code`.
- Context synchronization: `context-sync`.
- Final evidence and task status: `finish-task`.
- Module boundaries or a feature implementation: `modular-development`.
- UX, page structure, wireframes, or prototype: `prototyping`.
- Loading, runtime, network, or Core Web Vitals: `site-performance`.
- Metadata and SEO: use the available `seo` and `fixing-metadata` skills only when relevant.
- If available, `$ponytail` may guide a minimal complete implementation; never trade away security, accessibility, error handling, or acceptance criteria.

For approved-design implementation, use the wireframe for structure, the approved design for visual decisions, and `DESIGN.md` for project tokens. Preserve real content and existing behavior. A screenshot alone does not prove runtime or pixel-perfect behavior. For responsive work, test actual and intermediate viewports, long content, overflow, keyboard, and focus; do not impose a universal `1280px` container.

When the request is only for a visual mockup, do not proceed to application code, localhost, Figma creation, or deployment without separate authorization. An explicit request to use Figma or produce a browser prototype supplies authorization only for that requested artifact.

For metadata, use absolute production URLs for canonical and social-image fields. Do not invent URLs, contact details, or structured data; JSON-LD must match visible content. Check HTML, rendered DOM, HTTP headers, and structured data as separate evidence. CSP and Permissions Policy belong in HTTP headers.

Load only skills needed for the task. A skill or profile reference is not proof that it is installed; check availability before relying on it. Do not treat a static screenshot as runtime, accessibility, or performance evidence.

## Delegation and completion

- Handle simple work directly. For complex delegated work, define acceptance criteria first and use an independent Quality Supervisor before specialists.
- For every substantive project task, use `quality-supervisor` as the first triage role. It identifies scope, evidence, risks, relevant Skills, and the smallest useful specialist set. For a wireframe, select `prototyping` and keep the work in the parent session unless a registered role is required; do not add frontend or QA agents unless the requested work includes implementation or verification.
- For authorized implementation or context preparation with missing context, run `init-project`. Inspect the repository first, create only missing context files from verified evidence, and mark unsupported facts `UNKNOWN`. Preserve existing files; read-only tasks only report missing context.
- Use at most two specialists concurrently and at most three subagents for one task; do not run agents in the same writable directory without isolation.
- Keep QS as the quality gate from triage through final review. The parent starts only the selected specialists, waits for every result, and gives QS the diff and evidence. QS checks the acceptance criteria; on `FAIL`, route a bounded correction to the responsible specialist, rerun affected checks, and ask QS to review again. After two unsuccessful corrections, reassess and report `FAIL` or `PARTIAL`.
- Do not return a final task result before QS gives its verdict. After review, finish or stop every task-specific agent thread once its evidence is collected; do not delete the installed role definitions. If a thread cannot be closed, report it as outstanding.
- Run only applicable checks. Update existing project context after verified changes; preserve decision history and identify remaining risks.
- Report changed files, checks and evidence, skills and agents actually used, status (`PASS`, `PARTIAL`, `FAIL`, `BLOCKED`, or `NOT TESTED`), and outstanding work.
