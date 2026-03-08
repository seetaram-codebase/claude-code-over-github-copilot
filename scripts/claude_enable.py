#!/usr/bin/env python3
"""
Script to enable Claude Code proxy configuration.
Usage: claude_enable.py [master_key]
If master_key is not provided, it is read from .env in the current directory.
"""
import json
import sys
import os
import shutil
import datetime
from pathlib import Path


def load_master_key_from_env(env_path: Path) -> str:
    """Read LITELLM_MASTER_KEY from a .env file."""
    if not env_path.exists():
        print(f"❌ .env file not found at {env_path}. Run 'make setup' first.")
        sys.exit(1)
    for line in env_path.read_text(encoding='utf-8').splitlines():
        line = line.strip()
        if line.startswith('LITELLM_MASTER_KEY='):
            return line.split('=', 1)[1].strip().strip('"').strip("'")
    print("❌ LITELLM_MASTER_KEY not found in .env")
    sys.exit(1)


def main():
    # Accept key from CLI arg OR read from .env automatically
    if len(sys.argv) >= 2:
        master_key = sys.argv[1]
    else:
        env_file = Path(os.getcwd()) / '.env'
        master_key = load_master_key_from_env(env_file)

    claude_dir = Path.home() / '.claude'
    settings_file = claude_dir / 'settings.json'

    # Create .claude directory if it doesn't exist
    claude_dir.mkdir(exist_ok=True)

    # Backup existing settings
    if settings_file.exists():
        ts = datetime.datetime.now().strftime('%Y%m%d_%H%M%S')
        backup = settings_file.with_suffix(f'.json.backup.{ts}')
        shutil.copy2(settings_file, backup)
        print(f"📁 Backed up existing settings to {backup.name}")

    # Load existing settings or create empty dict
    settings = {}
    if settings_file.exists():
        try:
            with open(settings_file, 'r') as f:
                settings = json.load(f)
        except (json.JSONDecodeError, IOError):
            settings = {}

    # Add proxy configuration
    settings['env'] = {
        'ANTHROPIC_AUTH_TOKEN': master_key,
        'ANTHROPIC_BASE_URL': 'http://localhost:4444',
        'ANTHROPIC_MODEL': 'claude-sonnet-4',
        'ANTHROPIC_SMALL_FAST_MODEL': 'gpt-4'
    }

    # Update model to use
    settings['model'] = 'claude-sonnet-4'

    # Add schema if it's a new file
    if '$schema' not in settings:
        settings['$schema'] = 'https://json.schemastore.org/claude-code-settings.json'

    # Save updated settings
    with open(settings_file, 'w') as f:
        json.dump(settings, f, indent=2)

    print('✅ Claude Code configured to use local proxy (http://localhost:4444)')
    print("   Run 'make start' to start the LiteLLM proxy server")


if __name__ == '__main__':
    main()