#!/bin/bash
set -e

echo "Waiting for Ollama..."
until curl -s http://ollama:11434/api/tags > /dev/null 2>&1; do sleep 2; done

# Install OpenClaw
if ! command -v openclaw &> /dev/null; then
    curl -fsSL https://openclaw.ai/install.sh | bash
fi

# Clone and install Clawdstrike
CLAWDSTRIKE_DIR="/opt/clawdstrike"
if [ ! -d "$CLAWDSTRIKE_DIR/.git" ]; then
    sudo git clone https://github.com/backbay-labs/clawdstrike.git "$CLAWDSTRIKE_DIR"
    sudo chown -R openclaw:openclaw "$CLAWDSTRIKE_DIR"
fi

# Build Clawdstrike OpenClaw plugin
cd "$CLAWDSTRIKE_DIR/packages/clawdstrike-openclaw"
npm install
npm run build

# Install plugin into OpenClaw
openclaw plugins install --link "$CLAWDSTRIKE_DIR/packages/clawdstrike-openclaw"
openclaw plugins enable clawdstrike-security

# Configure for Ollama with Clawdstrike plugin (using bridge network hostname)
mkdir -p /home/openclaw/.openclaw
cat > /home/openclaw/.openclaw/openclaw.json << 'EOF'
{
  "provider": "ollama",
  "ollama": {
    "baseUrl": "http://ollama:11434",
    "model": "llama3.2:3b"
  },
  "gateway": {
    "host": "0.0.0.0",
    "port": 18789
  },
  "plugins": {
    "entries": {
      "clawdstrike-security": {
        "enabled": true,
        "config": {
          "policy": "/workspace/.devcontainer/policy.yaml",
          "mode": "deterministic",
          "logLevel": "info"
        }
      }
    }
  }
}
EOF

# Pull recommended model for Orin NX
echo "Pulling llama3.2:3b model..."
curl -X POST http://ollama:11434/api/pull -d '{"name": "llama3.2:3b"}' &

echo "Setup complete! Run 'openclaw' to start."
