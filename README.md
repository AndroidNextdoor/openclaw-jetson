# OpenClaw Jetson

Secure OpenClaw + Ollama devcontainer setup for NVIDIA Jetson Orin Nano Super.

## Features

- **Local LLM inference** via Ollama with GPU acceleration
- **Clawdstrike security** - policy-based access control for AI agents
- **Cloudflare Tunnel** - zero-trust remote access (optional)
- **Hardened containers** - non-root, capability-dropped, memory-limited

## Quick Start

1. Clone this repo into your workspace
2. Open in VS Code
3. Click "Reopen in Container" when prompted
4. Wait for setup to complete
5. Run `openclaw` in terminal

## Requirements

- NVIDIA Jetson Orin Nano Super (8GB)
- JetPack 6.x (L4T r36.x)
- Docker with NVIDIA runtime
- VS Code with Dev Containers extension

## Architecture

```
┌─────────────────────────────────────────────────────┐
│                  Bridge Network                      │
│  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐  │
│  │  openclaw   │  │   ollama    │  │ cloudflared │  │
│  │  (Node.js)  │──│  (LLM GPU)  │  │  (tunnel)   │  │
│  │  Port 18789 │  │  127.0.0.1  │  │  optional   │  │
│  └─────────────┘  └─────────────┘  └─────────────┘  │
└─────────────────────────────────────────────────────┘
```

## Security

### Container Hardening

| Measure | Implementation |
|---------|---------------|
| Non-root user | `openclaw` (UID 1000) |
| Network isolation | Internal bridge network |
| Ollama binding | `127.0.0.1` only |
| Privilege escalation | `no-new-privileges:true` |
| Capabilities | All dropped |
| Temp filesystem | `tmpfs` with noexec |

### Clawdstrike Policy

Policy file: `.devcontainer/policy.yaml`

- **Egress allowlist**: localhost, ollama, github.com, pypi.org, npm
- **Forbidden paths**: ~/.ssh, ~/.aws, ~/.gnupg, .env, *.pem, *.key, /proc, /sys
- **Rate limits**: 60 req/min, 100k tokens/min
- **Audit logging**: Enabled

### Memory Limits (8GB Unified)

| Container | Limit | Reserved |
|-----------|-------|----------|
| openclaw | 2GB | 1GB |
| ollama | 5GB | 4GB |
| cloudflared | 128MB | - |

## Cloudflare Tunnel (Optional)

For secure remote access without exposing ports:

1. Create tunnel at [Cloudflare Zero Trust](https://one.dash.cloudflare.com/) > Networks > Tunnels
2. Configure hostname: `your-subdomain.domain.com` → `http://openclaw:18789`
3. Create `.devcontainer/.env`:
   ```
   CLOUDFLARE_TUNNEL_TOKEN=your-token-here
   ```
4. Start with tunnel:
   ```bash
   docker compose --profile tunnel up -d
   ```

## Configuration

### Recommended Models

For Orin Nano Super (8GB):
- `llama3.2:3b` - Good balance of speed/quality
- `qwen3-vl:4b` - Vision-language model

### Files

| File | Purpose |
|------|---------|
| `.devcontainer/devcontainer.json` | VS Code config |
| `.devcontainer/docker-compose.yml` | Container orchestration |
| `.devcontainer/Dockerfile.openclaw` | OpenClaw container |
| `.devcontainer/post-create.sh` | Setup script |
| `.devcontainer/policy.yaml` | Clawdstrike security policy |
| `.devcontainer/.env` | Cloudflare token (create from .env.example) |

## License

MIT
