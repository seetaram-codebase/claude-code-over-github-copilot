# Makefile for Claude Code over GitHub Copilot model endpoints
# Cross-platform: supports Windows (PowerShell) and macOS/Linux (bash)

.PHONY: help setup install-claude start stop clean test verify claude-enable claude-disable claude-status list-models list-models-enabled

# ---------------------------------------------------------------------------
# OS detection
# ---------------------------------------------------------------------------
ifeq ($(OS),Windows_NT)
  PYTHON  = .\venv\Scripts\python.exe
  PIP     = .\venv\Scripts\pip.exe
  LITELLM = .\venv\Scripts\litellm.exe
  # Shell helpers
  MKDIR   = powershell -Command "if (-not (Test-Path 'scripts')) { New-Item -ItemType Directory -Path 'scripts' | Out-Null }"
  VENV_CREATE = python -m venv venv
  PIP_INSTALL = .\venv\Scripts\pip.exe install -r requirements.txt
  # Claude settings path  (expanded at recipe time via powershell)
  CLAUDE_SETTINGS = $$env:USERPROFILE\.claude\settings.json
else
  PYTHON  = ./venv/bin/python3
  PIP     = ./venv/bin/pip
  LITELLM = ./venv/bin/litellm
  MKDIR   = mkdir -p scripts
  VENV_CREATE = python3 -m venv venv
  PIP_INSTALL = ./venv/bin/pip install -r requirements.txt
  CLAUDE_SETTINGS = $(HOME)/.claude/settings.json
endif

# ---------------------------------------------------------------------------
# Default target
# ---------------------------------------------------------------------------
help:
ifeq ($(OS),Windows_NT)
	@powershell -Command "Write-Host 'Available targets:'; \
	  Write-Host '  make install-claude      - Install Claude Code desktop application'; \
	  Write-Host '  make setup               - Set up virtual environment and dependencies'; \
	  Write-Host '  make start               - Start LiteLLM proxy server'; \
	  Write-Host '  make test                - Test the proxy connection'; \
	  Write-Host '  make claude-enable       - Configure Claude Code to use local proxy'; \
	  Write-Host '  make claude-status       - Show current Claude Code configuration'; \
	  Write-Host '  make claude-disable      - Restore Claude Code to default settings'; \
	  Write-Host '  make stop                - Stop running processes'; \
	  Write-Host '  make list-models         - List all GitHub Copilot models'; \
	  Write-Host '  make list-models-enabled - List only enabled GitHub Copilot models'"
else
	@echo "Available targets:"
	@echo "  make install-claude      - Install Claude Code desktop application"
	@echo "  make setup               - Set up virtual environment and dependencies"
	@echo "  make start               - Start LiteLLM proxy server"
	@echo "  make test                - Test the proxy connection"
	@echo "  make claude-enable       - Configure Claude Code to use local proxy"
	@echo "  make claude-status       - Show current Claude Code configuration"
	@echo "  make claude-disable      - Restore Claude Code to default settings"
	@echo "  make stop                - Stop running processes"
	@echo "  make list-models         - List all GitHub Copilot models"
	@echo "  make list-models-enabled - List only enabled GitHub Copilot models"
endif

# ---------------------------------------------------------------------------
# Set up environment
# ---------------------------------------------------------------------------
setup:
ifeq ($(OS),Windows_NT)
	@powershell -Command "Write-Host 'Setting up environment...'"
	@$(MKDIR)
	$(VENV_CREATE)
	$(PIP_INSTALL)
	@powershell -Command "if (-not (Test-Path '.env')) { Write-Host 'Generating .env file...'; & .\venv\Scripts\python.exe generate_env.py } else { Write-Host '.env file already exists, skipping generation' }"
	@powershell -Command "Write-Host 'Setup complete'"
else
	@echo "Setting up environment..."
	@$(MKDIR)
	$(VENV_CREATE)
	$(PIP_INSTALL)
	@if [ ! -f .env ]; then echo "Generating .env file..."; $(PYTHON) generate_env.py; else echo ".env file already exists, skipping generation"; fi
	@echo "Setup complete"
endif

# ---------------------------------------------------------------------------
# Install Claude Code desktop application
# ---------------------------------------------------------------------------
install-claude:
ifeq ($(OS),Windows_NT)
	@powershell -Command "Write-Host 'Installing Claude Code desktop application...'; \
	  if (Get-Command npm -ErrorAction SilentlyContinue) { \
	    Write-Host 'Installing Claude Code via npm...'; \
	    npm install -g @anthropic-ai/claude-code; \
	    if ($$LASTEXITCODE -eq 0) { Write-Host 'Claude Code installed successfully' } \
	  } else { \
	    Write-Host 'npm not found. Install Node.js from https://nodejs.org/ then run: npm install -g @anthropic-ai/claude-code' }"
else
	@echo "Installing Claude Code desktop application..."
	@if command -v npm >/dev/null 2>&1; then \
	  echo "Installing Claude Code via npm..."; \
	  npm install -g @anthropic-ai/claude-code && echo "Claude Code installed successfully"; \
	else \
	  echo "npm not found. Install Node.js from https://nodejs.org/ then run: npm install -g @anthropic-ai/claude-code"; \
	fi
endif

# ---------------------------------------------------------------------------
# Start LiteLLM proxy
# ---------------------------------------------------------------------------
start:
ifeq ($(OS),Windows_NT)
	@powershell -Command "Write-Host 'Starting LiteLLM proxy...'"
	$(LITELLM) --config copilot-config.yaml --port 4444
else
	@echo "Starting LiteLLM proxy..."
	$(LITELLM) --config copilot-config.yaml --port 4444
endif

# ---------------------------------------------------------------------------
# Stop running processes
# ---------------------------------------------------------------------------
stop:
ifeq ($(OS),Windows_NT)
	@powershell -Command "Write-Host 'Stopping processes...'; Get-Process -Name 'litellm' -ErrorAction SilentlyContinue | Stop-Process -Force; Write-Host 'Processes stopped'"
else
	@echo "Stopping processes..."
	@pkill -f "litellm" 2>/dev/null && echo "Processes stopped" || echo "No litellm process found"
endif

# ---------------------------------------------------------------------------
# Test proxy connection
# ---------------------------------------------------------------------------
test:
ifeq ($(OS),Windows_NT)
	@powershell -Command " \
	  $$k = (Select-String -Path .env -Pattern 'LITELLM_MASTER_KEY' | ForEach-Object { $$_.Line.Split('=')[1].Trim('\"') }); \
	  $$b = '{\"model\":\"gpt-4\",\"messages\":[{\"role\":\"user\",\"content\":\"Hello\"}]}'; \
	  $$h = @{'Content-Type'='application/json';'Authorization'=\"Bearer $$k\"}; \
	  try { \
	    $$r = Invoke-RestMethod -Uri 'http://localhost:4444/chat/completions' -Method POST -Headers $$h -Body $$b; \
	    $$r | ConvertTo-Json -Depth 10; Write-Host 'Test completed successfully!' \
	  } catch { Write-Host \"Test failed: $$_\" }"
else
	@echo "Testing proxy connection..."
	@KEY=$$(grep LITELLM_MASTER_KEY .env | cut -d= -f2 | tr -d '"'); \
	 curl -s -X POST http://localhost:4444/chat/completions \
	   -H "Content-Type: application/json" \
	   -H "Authorization: Bearer $$KEY" \
	   -d '{"model":"gpt-4","messages":[{"role":"user","content":"Hello"}]}' | python3 -m json.tool \
	 && echo "Test completed successfully!" || echo "Test failed"
endif

# ---------------------------------------------------------------------------
# Configure Claude Code to use local proxy
# ---------------------------------------------------------------------------
claude-enable:
ifeq ($(OS),Windows_NT)
	@powershell -Command "if (-not (Test-Path '.env')) { Write-Host '❌ .env file not found. Run make setup first.'; exit 1 }"
	$(PYTHON) scripts\claude_enable.py
else
	@if [ ! -f .env ]; then echo "❌ .env file not found. Run make setup first."; exit 1; fi
	$(PYTHON) scripts/claude_enable.py
endif

# ---------------------------------------------------------------------------
# Restore Claude Code to default settings
# ---------------------------------------------------------------------------
claude-disable:
ifeq ($(OS),Windows_NT)
	@powershell -Command "Write-Host 'Restoring Claude Code to default settings...'"
	@powershell -Command " \
	  $$s = \"$$env:USERPROFILE\.claude\settings.json\"; \
	  if (Test-Path $$s) { \
	    $$ts = Get-Date -Format 'yyyyMMdd_HHmmss'; \
	    Copy-Item $$s \"$$env:USERPROFILE\.claude\settings.json.proxy_backup.$$ts\"; \
	    Write-Host \"Backed up proxy settings\" \
	  }; \
	  $$b = Get-Item \"$$env:USERPROFILE\.claude\settings.json.backup.*\" -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending; \
	  if ($$b) { Copy-Item $$b[0].FullName $$s; Write-Host \"Restored settings from $$($$b[0].FullName)\" } \
	  else { & .\venv\Scripts\python.exe scripts\claude_disable.py }"
else
	@echo "Restoring Claude Code to default settings..."
	@SETTINGS="$(HOME)/.claude/settings.json"; \
	 if [ -f "$$SETTINGS" ]; then \
	   TS=$$(date +%Y%m%d_%H%M%S); \
	   cp "$$SETTINGS" "$(HOME)/.claude/settings.json.proxy_backup.$$TS"; \
	   echo "Backed up proxy settings"; \
	 fi; \
	 BACKUP=$$(ls -t "$(HOME)/.claude/settings.json.backup."* 2>/dev/null | head -1); \
	 if [ -n "$$BACKUP" ]; then \
	   cp "$$BACKUP" "$$SETTINGS"; echo "Restored settings from $$BACKUP"; \
	 else \
	   $(PYTHON) scripts/claude_disable.py; \
	 fi
endif

# ---------------------------------------------------------------------------
# Show current Claude Code configuration
# ---------------------------------------------------------------------------
claude-status:
ifeq ($(OS),Windows_NT)
	@powershell -Command " \
	  $$s = \"$$env:USERPROFILE\.claude\settings.json\"; \
	  Write-Host 'Current Claude Code configuration:'; \
	  Write-Host '=================================='; \
	  if (Test-Path $$s) { \
	    Write-Host \"Settings file: $$s\"; \
	    Get-Content $$s | & .\venv\Scripts\python.exe -m json.tool; \
	    $$c = Get-Content $$s -Raw; \
	    if ($$c -match 'localhost:4444') { \
	      Write-Host 'Status: Using local proxy'; \
	      try { Invoke-RestMethod -Uri 'http://localhost:4444/health' -TimeoutSec 2 | Out-Null; Write-Host 'Proxy server: Running' } \
	      catch { Write-Host 'Proxy server: Not running (run make start)' } \
	    } else { Write-Host 'Status: Using default Anthropic servers' } \
	  } else { \
	    Write-Host 'No settings file found - using Claude Code defaults'; \
	    Write-Host 'Status: Using default Anthropic servers' \
	  }"
else
	@echo "Current Claude Code configuration:"
	@echo "=================================="
	@SETTINGS="$(HOME)/.claude/settings.json"; \
	 if [ -f "$$SETTINGS" ]; then \
	   echo "Settings file: $$SETTINGS"; \
	   python3 -m json.tool "$$SETTINGS"; \
	   if grep -q "localhost:4444" "$$SETTINGS" 2>/dev/null; then \
	     echo "Status: Using local proxy"; \
	     curl -s --max-time 2 http://localhost:4444/health >/dev/null 2>&1 \
	       && echo "Proxy server: Running" \
	       || echo "Proxy server: Not running (run make start)"; \
	   else \
	     echo "Status: Using default Anthropic servers"; \
	   fi \
	 else \
	   echo "No settings file found - using Claude Code defaults"; \
	   echo "Status: Using default Anthropic servers"; \
	 fi
endif

# ---------------------------------------------------------------------------
# List available GitHub Copilot models
# ---------------------------------------------------------------------------
list-models:
ifeq ($(OS),Windows_NT)
	@powershell -Command "Write-Host 'Listing available GitHub Copilot models...'"
	@bash list-copilot-models.sh
else
	@echo "Listing available GitHub Copilot models..."
	@bash list-copilot-models.sh
endif

# List only enabled models
list-models-enabled:
ifeq ($(OS),Windows_NT)
	@powershell -Command "Write-Host 'Listing enabled GitHub Copilot models...'"
	@bash list-copilot-models.sh --enabled-only
else
	@echo "Listing enabled GitHub Copilot models..."
	@bash list-copilot-models.sh --enabled-only
endif
