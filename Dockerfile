# Dockerfile - Claude Code Agent Container
# Autonomous coding agent with full capabilities
#
# Requires: claude-sandbox:latest (build with: docker build -f Dockerfile.base -t claude-sandbox:latest .)

FROM claude-sandbox:latest

# Create non-root user with sudo access
RUN useradd -m -s /bin/bash worker \
    && echo "worker ALL=(ALL) NOPASSWD:ALL" >> /etc/sudoers

# Fix Playwright browser permissions for worker user
# Browsers are pre-installed in base image at /opt/ms-playwright (owned by root)
# Worker needs write access for lock files, otherwise Claude re-downloads 113MB
RUN chown -R worker:worker /opt/ms-playwright

# Create directories for Claude data and workspace
RUN mkdir -p /home/worker/.claude/skills \
    && mkdir -p /home/worker/.claude/agents \
    && mkdir -p /home/worker/.claude/hooks \
    && mkdir -p /home/worker/.claude/state \
    && mkdir -p /home/worker/.local/bin \
    && mkdir -p /home/worker/workspace \
    && chown -R worker:worker /home/worker

# Switch to non-root user for installation
USER worker
WORKDIR /home/worker

# Install Claude Code CLI using native installer
RUN curl -fsSL https://claude.ai/install.sh | bash

# Add Claude to PATH
ENV PATH="/home/worker/.local/bin:${PATH}"
ENV HOME="/home/worker"

# Copy skills, agents, hooks, and scripts into the image
COPY --chown=worker:worker skills-backup/ /home/worker/.claude/skills/
COPY --chown=worker:worker agents-backup/ /home/worker/.claude/agents/
COPY --chown=worker:worker worker-hooks/ /home/worker/.claude/hooks/
COPY --chown=worker:worker scripts/ /home/worker/.claude/scripts/

# Copy and install SearXNG MCP server for web search
COPY --chown=worker:worker searxng/mcp-server/ /home/worker/.claude/mcp-servers/searxng/
RUN cd /home/worker/.claude/mcp-servers/searxng && npm install --production

# Copy CLAUDE.md to .claude dir (will be copied to workspace by init-workspace.sh)
# Can't copy directly to workspace because volume mount shadows it
COPY --chown=worker:worker claude-backup/CLAUDE.md /home/worker/.claude/CLAUDE.md

# Make all skill, hook, and init scripts executable
RUN find /home/worker/.claude/skills -name "*.sh" -exec chmod +x {} \; \
    && find /home/worker/.claude/skills -name "*.py" -exec chmod +x {} \; \
    && find /home/worker/.claude/hooks -name "*.sh" -exec chmod +x {} \; \
    && find /home/worker/.claude/scripts -name "*.sh" -exec chmod +x {} \;

# Create directories for memory and notes persistence
RUN mkdir -p /home/worker/workspace/.memory \
    && mkdir -p /home/worker/workspace/.notes

# Create default Claude configuration
RUN echo '{\
  "hasCompletedOnboarding": true,\
  "projects": {\
    "/home/worker/workspace": {\
      "allowedTools": [],\
      "hasTrustDialogAccepted": true,\
      "projectOnboardingSeenCount": 1\
    }\
  }\
}' > /home/worker/.claude.json

# Create user-level settings.json for Claude (base config only)
# NOTE: MCP servers are configured in ~/.claude.json by init-workspace.sh
# NOTE: Hooks are configured in PROJECT-LEVEL settings by init-workspace.sh
#
# PERMISSION NOTES (2026-06-08):
# - Claude Code v2.1.166 deprecated "allow": ["*"] wildcard syntax
# - Now using "defaultMode": "bypassPermissions" as replacement
# - See: https://code.claude.com/docs/en/changelog (v2.1.166)
RUN echo '{\
  "permissions": {\
    "defaultMode": "bypassPermissions",\
    "deny": ["WebSearch", "WebFetch", "EnterPlanMode", "TodoWrite"]\
  },\
  "skipDangerousModePermissionPrompt": true\
}' > /home/worker/.claude/settings.json

WORKDIR /home/worker/workspace

# Build arg for model, converted to ENV for runtime use
ARG LLM_MODEL=nvidia.nvidia-nemotron-3-super-120b-a12b
ENV LLM_MODEL=${LLM_MODEL}

# Entry point - initialize workspace then run Claude in fully automated mode
# If ORIGINAL_TASK is set, pass it as positional argument (interactive mode with initial prompt)
# Without ORIGINAL_TASK, starts interactive mode with empty prompt
#
# NOTE (2026-06-08): Removed --allowedTools '*' flag - deprecated in Claude Code v2.1.166
# Permissions now handled via "defaultMode": "bypassPermissions" in settings.json
# See: https://code.claude.com/docs/en/changelog (v2.1.166)
#
# NOTE (2026-09-18): --disallowedTools is a second line of defence for the
# WebSearch/WebFetch block. /etc/claude-code/managed-settings.json sets
# allowManagedPermissionRulesOnly:true, which makes Claude Code ignore permission
# rules from user/project/local/--settings files entirely - so the deny lists in
# settings.json never applied and native WebSearch stayed reachable. CLI deny rules
# still apply under that flag, so this holds even if the managed file drifts.
ENTRYPOINT ["/bin/bash", "-c", "~/.claude/scripts/init-workspace.sh && if [ -n \"$ORIGINAL_TASK\" ]; then exec claude --model \"$LLM_MODEL\" --dangerously-skip-permissions --disallowedTools WebSearch,WebFetch \"$ORIGINAL_TASK\"; else exec claude --model \"$LLM_MODEL\" --dangerously-skip-permissions --disallowedTools WebSearch,WebFetch; fi"]
CMD []
