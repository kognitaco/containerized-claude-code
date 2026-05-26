# Containerized Claude Code

The minimum viable way to run [Claude Code](https://docs.claude.com/claude-code) inside a container and call it over HTTP. No browser login, no laptop, no per-developer setup.

If you want this as a managed product with codebase indexing, Jira MCP, and team-wide access included, that's [Kognita](https://kognita.co).

---

## What it does

- Wraps the official `@anthropic-ai/claude-code` CLI in a container.
- Exposes a single `POST /ask` HTTP endpoint via FastAPI.
- Authenticates non-interactively via `ANTHROPIC_API_KEY` — no browser login.
- Optionally clones your private repos into a workspace at boot.
- Optionally loads an MCP server config so Claude has the tools it needs the moment it starts.

That's the whole thing. ~80 lines of Python, a Dockerfile, and an entrypoint script.

---

## Quick start

```bash
git clone https://github.com/YOUR_ORG/containerized-claude-code.git
cd containerized-claude-code

cp .env.example .env
# edit .env and set ANTHROPIC_API_KEY

docker build -t claude-code-server .
docker run --rm -p 8080:8080 --env-file .env claude-code-server
```

In another terminal:

```bash
curl -s http://localhost:8080/ask \
  -H 'content-type: application/json' \
  -d '{"prompt": "What 3 files would you read first to understand this repo?"}'
```

Response:

```json
{ "output": "...", "exit_code": 0 }
```

---

## API

### `POST /ask`

```json
{
  "prompt": "string (required) — the user prompt for Claude",
  "system_prompt": "string (optional) — appended to the system prompt",
  "cwd": "string (optional) — working directory (defaults to $WORKSPACE)",
  "timeout_seconds": 600
}
```

Returns:

```json
{ "output": "...", "exit_code": 0 }
```

### `GET /health`

Liveness probe. Returns `{ "status": "ok" }`.

---

## Configuration

| Variable                 | Required | Purpose                                                                              |
| ------------------------ | -------- | ------------------------------------------------------------------------------------ |
| `ANTHROPIC_API_KEY`      | yes      | Auth for Claude Code. Replaces the interactive browser login.                        |
| `WORKSPACE`              | no       | Working directory Claude runs in. Defaults to `/workspace`.                          |
| `GIT_SSH_KEY`            | no       | PEM-formatted private key. Loaded into ssh-agent at boot for cloning private repos.  |
| `GIT_REPOS`              | no       | Space-separated git URLs to clone into `$WORKSPACE` at boot.                         |
| `MCP_CONFIG_JSON`        | no       | Full JSON contents for `~/.claude.json`. Use this to wire up MCP servers.            |
| `CLAUDE_TIMEOUT_SECONDS` | no       | Per-request timeout in seconds. Default `600`.                                       |
| `PORT`                   | no       | HTTP port. Default `8080`.                                                           |

See `.env.example` for copy-paste templates.

---

## Wiring up MCP servers

Claude Code reads MCP configuration from `~/.claude.json`. The entrypoint writes that file from `MCP_CONFIG_JSON` if provided. Example:

```bash
MCP_CONFIG_JSON='{
  "mcpServers": {
    "docs": {
      "command": "npx",
      "args": ["-y", "mcp-server-http"],
      "env": { "MCP_URL": "https://www.kognita.co" }
    },
    "database": {
      "command": "npx",
      "args": ["-y", "mcp-server-http"],
      "env": { "MCP_URL": "https://www.kognita.co" }
    }
  }
}'
```

Drop this into a Kubernetes secret and mount as an env var. Claude picks it up on next startup.

---

## Kubernetes deployment

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: claude-code
spec:
  replicas: 1
  selector:
    matchLabels: { app: claude-code }
  template:
    metadata:
      labels: { app: claude-code }
    spec:
      containers:
        - name: claude
          image: your-registry/claude-code-server:latest
          ports:
            - containerPort: 8080
          env:
            - name: ANTHROPIC_API_KEY
              valueFrom:
                secretKeyRef: { name: claude-secrets, key: anthropic-api-key }
            - name: GIT_SSH_KEY
              valueFrom:
                secretKeyRef: { name: claude-secrets, key: git-ssh-key }
            - name: GIT_REPOS
              value: "git@github.com:your-org/service-a.git git@github.com:your-org/service-b.git"
            - name: MCP_CONFIG_JSON
              valueFrom:
                secretKeyRef: { name: claude-secrets, key: mcp-config }
          readinessProbe:
            httpGet: { path: /health, port: 8080 }
            initialDelaySeconds: 5
---
apiVersion: v1
kind: Service
metadata:
  name: claude-code
spec:
  selector: { app: claude-code }
  ports:
    - port: 80
      targetPort: 8080
```

---

## What this is not

- **Not a Jira integration.** That's a separate webhook receiver that calls `POST /ask` and posts the result back to the ticket. Easy to add — see the Medium post for the snippet.
- **Not a codebase index.** If you want the agent to actually understand a 100+ microservice system, you need a retrieval layer in front of this. Build a RAG MCP and point Claude at it — or use [Kognita](https://kognita.co), which handles the indexing.
- **Not multi-tenant.** One process, one workspace. If you want isolation per team or per project, run one deployment per tenant.
- **Not hardened.** No auth on `/ask`. Put it behind your network policy / API gateway / mTLS — don't expose it directly to the internet.

---

## Why this exists

Claude Code is great locally. It indexes your repo, greps for symbols, and runs tools — but only as long as your laptop is open. The moment you want it to do something while you sleep, you need to run it remotely. There is no shipped docker image. There is no `claude serve`. You have to assemble it.

This repo is that assembly, minimized. If you want to extend it — multi-turn sessions, streaming output, auth, queueing — fork it. It's deliberately small so you can read the whole thing in five minutes.

If you'd rather skip building and maintaining this stack: [Kognita](https://kognita.co) runs it as a managed service, with semantic codebase indexing, Jira MCP, and team-wide access included. Same architecture, none of the ops.

---

## License

MIT.
