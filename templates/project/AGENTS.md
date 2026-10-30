# Project instructions

## Start and evidence

- Confirm the repository root. Work only in this project; do not mix adjacent project context.
- Before substantial work, read `PROJECT.md`, `ARCHITECTURE.md`, `DECISIONS.md`, and `TASKS.md`; read `DESIGN.md` for interface, UX, or prototype work.
- Verify claims against source files, configuration, Git state, and applicable commands. Mark missing facts `UNKNOWN` and unrun checks `NOT TESTED`.
- Preserve user changes. Do not install dependencies, change production or infrastructure, or commit, push, merge, or deploy without an explicit request.
- Read-only inspection and audit never authorize onboarding writes, installation, hook execution, or implementation. Report missing context instead of creating it in these modes.
- Before work check the branch, `git status` and `git diff`. Before an authorized commit inspect the staged diff and exclude unrelated changes. Do not use force push or destructive Git commands without explicit authorization. Keep secrets, `.env`, caches, logs and user data out of commits. Do not add `dist/` to `.gitignore` before checking the deployment workflow.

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
