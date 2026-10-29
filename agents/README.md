# Codex Kit agents

`profiles/` contains all 16 original Markdown role profiles. The pilot Codex agents are TOML configurations in `.codex/agents/` at the repository root and are installed to `~/.codex/agents/` by the kit installer.

The first pilot includes `project-analyst`, `quality-supervisor`, `frontend-engineer`, `qa-engineer`, and `workflow-engineer`. Profiles are instructions for bounded roles; they do not create a separate permission boundary. Agents inherit the parent session's capabilities and permissions.

Skills listed in a profile are recommendations. Confirm that each skill is available in the active Codex session before relying on it.