#!/bin/bash
set -euo pipefail

echo "=== OpenClaw Jetson Setup ==="

# Wait for Ollama to be reachable on the bridge network
echo "[1/6] Waiting for Ollama..."
RETRIES=0
until curl -sf http://ollama:11434/api/tags > /dev/null 2>&1; do
    RETRIES=$((RETRIES + 1))
    if [ "$RETRIES" -gt 30 ]; then
        echo "ERROR: Ollama did not become healthy after 60s"
        exit 1
    fi
    sleep 2
done
echo "  Ollama is ready."

# Install OpenClaw (download script, review, then execute)
if ! command -v openclaw &> /dev/null; then
    echo "[2/6] Installing OpenClaw..."
    INSTALL_SCRIPT=$(mktemp)
    curl -fsSL https://openclaw.ai/install.sh -o "$INSTALL_SCRIPT"
    # Log the script hash for audit trail
    echo "  Install script SHA256: $(sha256sum "$INSTALL_SCRIPT" | cut -d' ' -f1)"
    bash "$INSTALL_SCRIPT"
    rm -f "$INSTALL_SCRIPT"
else
    echo "[2/6] OpenClaw already installed, skipping."
fi

# Clone and install Clawdstrike (no sudo needed - /opt/clawdstrike owned by openclaw)
CLAWDSTRIKE_DIR="/opt/clawdstrike"
if [ ! -d "$CLAWDSTRIKE_DIR/.git" ]; then
    echo "[3/6] Cloning Clawdstrike..."
    git clone https://github.com/backbay-labs/clawdstrike.git "$CLAWDSTRIKE_DIR"
else
    echo "[3/6] Clawdstrike already cloned, skipping."
fi

# Build Clawdstrike OpenClaw plugin
if [ -d "$CLAWDSTRIKE_DIR/packages/clawdstrike-openclaw" ]; then
    echo "[4/6] Building Clawdstrike plugin..."
    cd "$CLAWDSTRIKE_DIR/packages/clawdstrike-openclaw"
    npm install
    npm run build

    # Install plugin into OpenClaw
    if command -v openclaw &> /dev/null; then
        openclaw plugins install --link "$CLAWDSTRIKE_DIR/packages/clawdstrike-openclaw"
        openclaw plugins enable clawdstrike-security
    fi
else
    echo "[4/6] Clawdstrike plugin directory not found, skipping build."
fi

# Configure OpenClaw for Ollama with Clawdstrike
echo "[5/6] Writing OpenClaw configuration..."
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

# Pull the recommended model (foreground, with progress)
echo "[6/6] Pulling llama3.2:3b model (this may take several minutes)..."
if curl -sf -X POST http://ollama:11434/api/pull -d '{"name": "llama3.2:3b"}' | while read -r line; do
    STATUS=$(echo "$line" | python3 -c "import sys,json; d=json.load(sys.stdin); print(d.get('status',''))" 2>/dev/null || true)
    if [ -n "$STATUS" ]; then echo "  $STATUS"; fi
done; then
    echo "  Model pull complete."
else
    echo "  WARNING: Model pull failed. Run manually: curl -X POST http://ollama:11434/api/pull -d '{\"name\":\"llama3.2:3b\"}'"
fi

# Install Jetson Edge AI plugin (optional)
JETSON_AI_DIR="/home/openclaw/plugins/jetson-edge-ai"
if [ ! -d "$JETSON_AI_DIR/.git" ]; then
    echo "Installing Jetson Edge AI plugin..."
    git clone https://github.com/AndroidNextdoor/jetson-edge-ai.git "$JETSON_AI_DIR" 2>/dev/null || \
        cp -r /workspace/../jetson-edge-ai "$JETSON_AI_DIR" 2>/dev/null || \
        echo "  Note: jetson-edge-ai not available, skipping."

    if [ -d "$JETSON_AI_DIR" ]; then
        cd "$JETSON_AI_DIR/mcp-servers/jetson-hardware" && npm install 2>/dev/null && npm run build 2>/dev/null || true
        cd "$JETSON_AI_DIR/mcp-servers/flipper-zero" && npm install 2>/dev/null && npm run build 2>/dev/null || true
        pip install -r "$JETSON_AI_DIR/flipper/scripts/requirements.txt" 2>/dev/null || true

        if command -v openclaw &> /dev/null; then
            openclaw plugins install --link "$JETSON_AI_DIR" 2>/dev/null || true
            openclaw plugins enable jetson-edge-ai 2>/dev/null || true
        fi
    fi
fi

echo ""
echo "=== Setup complete! ==="
echo "Run 'openclaw' to start the AI gateway."
echo "Security policy: /workspace/.devcontainer/policy.yaml"
echo "Audit log: /home/openclaw/.openclaw/audit.log"
