import asyncio
import os
from typing import Optional

from fastapi import FastAPI, HTTPException
from pydantic import BaseModel

WORKSPACE = os.environ.get("WORKSPACE", "/workspace")
CLAUDE_BIN = os.environ.get("CLAUDE_BIN", "claude")
DEFAULT_TIMEOUT = int(os.environ.get("CLAUDE_TIMEOUT_SECONDS", "600"))

app = FastAPI(title="Containerized Claude Code")


class AskRequest(BaseModel):
    prompt: str
    system_prompt: Optional[str] = None
    cwd: Optional[str] = None
    timeout_seconds: Optional[int] = None


class AskResponse(BaseModel):
    output: str
    exit_code: int


@app.get("/health")
async def health() -> dict:
    return {"status": "ok"}


@app.post("/ask", response_model=AskResponse)
async def ask(req: AskRequest) -> AskResponse:
    if not req.prompt.strip():
        raise HTTPException(400, "prompt is required")

    args = [CLAUDE_BIN, "--print", "--dangerously-skip-permissions"]
    if req.system_prompt:
        args += ["--append-system-prompt", req.system_prompt]
    args.append(req.prompt)

    proc = await asyncio.create_subprocess_exec(
        *args,
        cwd=req.cwd or WORKSPACE,
        stdout=asyncio.subprocess.PIPE,
        stderr=asyncio.subprocess.PIPE,
    )

    try:
        stdout, stderr = await asyncio.wait_for(
            proc.communicate(), timeout=req.timeout_seconds or DEFAULT_TIMEOUT
        )
    except asyncio.TimeoutError:
        proc.kill()
        await proc.wait()
        raise HTTPException(504, "Claude invocation timed out")

    if proc.returncode != 0:
        raise HTTPException(
            500,
            f"claude exited {proc.returncode}: {stderr.decode(errors='replace')[:2000]}",
        )

    return AskResponse(output=stdout.decode(errors="replace"), exit_code=proc.returncode)
