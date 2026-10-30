---
name: web-clone
description: Reproduce an authorized website or interaction from verified source and browser evidence, using the selected project and isolated browser tools.
---
# Website reproduction for Codex

Keep the original source, references and licenses. Work in the project selected by
the user; never create a fixed directory under another person's home. Resolve this
Skill's scripts and references from the installed Skill directory, not a machine path.

1. Confirm scope: faithful reproduction, visual reference, or new content using an
   approved structure. An analysis/mockup request does not authorize implementation.
2. Find the actual source and license first. Verify executable examples in secondary
   analyses against that source. Public availability alone does not grant reuse rights.
3. Inspect the source site through an available built-in browser tool or an isolated
   headless context. Never use the user's browser profile, cookies or tabs. Do not
   launch visible windows or install dependencies without authorization.
4. Record structure, representative routes, responsive states, interactions, assets,
   fonts, loading/errors and console/network evidence. Use safe mock fixtures for
   server-only behavior; do not claim cloned authentication, payment or private APIs.
5. Assess complexity and choose the smallest faithful implementation. See
   `references/assessment.md`, `references/complex-playbooks.md` and, when relevant,
   `references/static-mirror.md`. Preserve source evidence before changing it.
6. Build only in the authorized project. Do not run the bundled `init-clone.mjs`:
   it assumes a fixed external project directory. Reuse the project's own structure.
7. Verify applicable pages and states in a browser, including intermediate viewports,
   keyboard/focus and long content. Compare original and result with equal conditions;
   code inspection alone is not runtime or pixel-perfect evidence.
8. Report changed files, sources, license obligations, verified differences and
   NOT TESTED. Use `references/deliverables.md` for requested reports, and
   `references/design-dna.md` for approved visual reinterpretation, not exact copying.

For WebGL/Canvas use `references/effect-extraction.md`, `references/reverse-engineering.md`
and `references/marbles-case.md`. Label SOURCE/PARTIAL/GUESS; reproduce the actual
algorithm and state before cosmetic adjustment. Do not disguise errors with arbitrary
brightness, timing or coordinate changes.

Bundled scripts are optional helpers. Read their arguments and verify output paths
before invoking them. Run Node scripts by absolute paths resolved from this Skill and
use absolute output paths inside the authorized project. Do not execute platform-specific
shell examples from reference notes verbatim. Browser helpers require an available
Playwright package and browser; prefer existing supported browser tools when available.
If dependencies are missing, report them and request installation only when necessary.
Never disable TLS verification or alter global certificate settings to make a script work.
