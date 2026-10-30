---
name: update-cli-config
description: Inspect or change explicitly requested Codex CLI configuration in config.toml, preserving existing user settings and credentials.
metadata:
  surfaces:
    - cli
---
# Codex CLI configuration

Use `$CODEX_HOME/config.toml` when CODEX_HOME is set; otherwise use `~/.codex/config.toml`.
Trusted projects may also contain `.codex/config.toml`. These are TOML files.

1. Identify the active Codex version and the requested setting. Read only relevant
   sections; never print credentials or the whole configuration.
2. Check the exact key and supported value in current official documentation:
   https://learn.chatgpt.com/docs/config-file/config-basic
   Do not copy keys from another agent's configuration or invent a schema.
3. For an inspection request, report current state without writes. For an authorized
   change, preserve all unrelated values and comments; back up the original outside
   the repository before editing. Never weaken permissions without explicit authority.
4. Validate TOML with an already available parser and the supported Codex command for
   that setting. Report what is saved versus what the current session actually uses.
   Report restart requirements or NOT TESTED rather than assuming activation.

Do not install software, transfer authentication, or edit Cursor configuration as part
of a Codex setting change. If the requested option belongs to a desktop setting rather
than config.toml, use its supported setting surface instead.
