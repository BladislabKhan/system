---
name: create-subagent
description: Create an explicitly requested reusable Codex subagent TOML role with bounded responsibilities and verification requirements.
disable-model-invocation: true
---
# Create a Codex role

Check existing roles first; reuse a suitable role rather than creating duplicates.
Use `.codex/agents/<name>.toml` in the selected project, or
`$CODEX_HOME/agents/<name>.toml` (`~/.codex/agents/` by default) for a personal role.
Do not change global scope unless requested. Preserve existing files and user edits.

Use the current official format:
https://learn.chatgpt.com/docs/agent-configuration/subagents

```toml
name = "reviewer"
description = "Read-only review of assigned changes with evidence and concrete findings."
developer_instructions = '''
Read the assigned scope. Do not edit files. Verify findings against source and tests.
Return evidence, blockers and checks that remain NOT TESTED. Do not claim PASS based
only on another agent's report.
'''
```

Tailor the role to the user's actual task: purpose, file ownership, input, allowed
actions, acceptance evidence and output. Inherit model and reasoning settings unless
the user requests an override. A role does not grant permissions or create a sandbox.
Respect project delegation limits and the QS lifecycle. Creating a reusable role does
not by itself authorize launching it or creating a new user-owned chat.

Validate TOML with an existing parser, inspect the saved diff and check whether the
role is available in a new supported session. If discovery cannot be tested, report
NOT TESTED; a saved file alone is not runtime evidence.
