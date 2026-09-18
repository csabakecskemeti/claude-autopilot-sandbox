# Changelog

All notable changes to Claude Autopilot Sandbox will be documented in this file.

## [Unreleased]

### Fixed
- **Web search 400 errors** — the agent could reach the native `WebSearch` tool, which fails against a local LLM backend with `litellm.BadRequestError: ... When using 'tool_choice', 'tools' must be set`. Native `WebSearch`/`WebFetch` are Anthropic server-side tools: LiteLLM strips the `web_search_20250305` server tool when translating to OpenAI format but still forwards `tool_choice`, so vLLM rejects the request.
  - Root cause: `managed-settings.json` sets `allowManagedPermissionRulesOnly: true`, which makes Claude Code **ignore permission rules from user, project, local and `--settings` files entirely** — so the `"deny": ["WebSearch", "WebFetch", ...]` lists in `~/.claude/settings.json` and `~/workspace/.claude/settings.json` had no effect and the tools stayed reachable.
  - Moved the `WebSearch` / `WebFetch` / `EnterPlanMode` / `TodoWrite` denies into `worker-managed/managed-settings.json` and `supervisor-managed/managed-settings.json`, the only source of permission rules under that flag.
  - Added `--disallowedTools WebSearch,WebFetch` to the agent `ENTRYPOINT` and to the supervisor's `claude` invocation as a second line of defence (CLI deny rules still apply under `allowManagedPermissionRulesOnly`).
  - `CLAUDE.md` now names the search tool by its exact id, `mcp__searxng__web_search`, and states that the built-in tools are denied — the previous wording ("use the `web_search` MCP tool") led the agent to the built-in one.

### Changed (Makefile CLI)
- **`make worker`** with **`W=`** (label), **`TASK=`**, **`TASKFILE=`**; lifecycle uses **`W=<full_worker_run_id>`** for **`worker-info`**, **`attach`**, **`stop`**, **`worker-clean`**, **`worker-remove`**.
- **`make workers`** / **`workers-clean`**; **`scripts/pick-running-worker.sh`** when `W=` is omitted on **`attach`**, **`worker-info`**, and **`stop`** (one runner auto-selected; menu if several).
- Removed: **`make run`**, **`task-*`** targets. **Synonyms on Make:** **`W=`** / **`w=`** / **`WORKER=`**, **`T=`** / **`TASK=`**, **`TF=`** / **`TASKFILE=`** (start); **`W=`** / **`w=`** / **`WORKER=`** for full run id on lifecycle targets. **BSD make:** `stop` / `attach` / `worker-info` use shell (no GNU **`$(or …)`**).

## [1.1.0] - 2026-03-25

### Added
- **Browser Skill** (`/browser`) - New skill wrapping Playwright CLI
  - Screenshots save to files (no binary in response)
  - 4x fewer tokens vs MCP approach
  - Commands: navigate, snapshot, click, type, screenshot
- **QA Agent** (`qa-agent`) - Verifies test coverage before supervisor
  - Runs in isolated context
  - Checks requirements coverage, UI verification, edge cases
  - Returns VERIFIED or GAPS FOUND
- **Task Completion Loop** - Documented full workflow
  - plan → tasks → work → test → qa-agent → supervisor
  - See `docs/TASK_COMPLETION_LOOP.md`
- **TODO.md** - Project-level todo tracking with dates and status

### Fixed
- **Hook Timeout** - Increased from 60s to 300s for large transcripts
- **Hook Content Truncation** - Tool results capped at 10KB, outputs at 20KB
- **Session Crashes** - Replaced MCP with CLI (MCP returned binary data that crashed local LLMs)
- **Extended Thinking Error** - Added `MAX_THINKING_TOKENS=0` for local LLM compatibility

### Changed
- **Playwright MCP → CLI** - Switched from `@playwright/mcp` to `@playwright/cli`
  - CLI saves screenshots to files instead of returning binary in response
  - Designed specifically for AI coding agents with filesystem access
- **Websearch Skill** - Now uses `/browser` skill (Playwright CLI)
- **Web-Researcher Subagent** - Updated to use `/browser` skill
- **CLAUDE.md** - Replaced MCP instructions with `/browser` skill usage
- **Supervisor** - Uses marker file for completion detection

### Removed
- **Playwright MCP** - Removed MCP server registration (replaced by CLI)
- **Whoogle Websearch** - Removed `websearch-whoogle-backup/` skill
- **Deprecated Skills** - Removed `/notes`, `/code-runner`, `/api-tester` (unused)

### Infrastructure
- **Xvfb** - Starts automatically for headless browser
- **Dockerfile** - Installs `@playwright/cli` instead of `@playwright/mcp`

## [1.0.0] - 2026-03-21

### Added
- **Langfuse Tracing** - Full session tracing with Langfuse integration
  - Stop hook captures every turn (user → assistant)
  - Aggregates LLM responses and token usage
  - Records tool calls as spans
  - Groups traces by session ID
- **Plan Skill** (`/plan`) - Create implementation plans without approval
- **Tasks Skill** (`/tasks`) - Track task progress during autonomous operation
- **Vision Skill** (`/vision`) - Screenshot and analyze UIs, verify web apps
- **Supervisor System** - Autonomous loop that keeps Claude working
- **Docker Sandbox** - Isolated container with full tool access
- **Local LLM Support** - Works with LM Studio, Ollama, vLLM, etc.
- **Workspace Isolation** - Separate workspaces per project

### Configuration
- Environment-based configuration via `.env`
- Project-level Claude Code settings via `init-workspace.sh`
- Hooks directory for extensibility

### Documentation
- README with quick start and architecture
- USER_MANUAL with detailed usage guide
- TRACING.md with Langfuse setup instructions
- Example screenshots for todo app task

### Skills
- `/plan` - Implementation planning
- `/tasks` - Task tracking
- `/vision` - Image analysis and UI verification
- `/supervisor` - Progress evaluation
- `/websearch` - Web search via Whoogle
- `/memory` - Persistent memory
- `/notes` - Note-taking
- `/pkg-install` - Package installation
- `/code-runner` - Code execution
- `/file-convert` - File format conversion
- `/api-tester` - HTTP API testing
- `/sql-query` - SQL query execution

### Subagents
- `debugger` - Bug investigation
- `web-search-subagent` - Research tasks
- `code-reviewer` - Code quality review
