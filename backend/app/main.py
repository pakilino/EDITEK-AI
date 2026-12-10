import os
from typing import Literal

import httpx
from dotenv import load_dotenv
from fastapi import FastAPI, Header, HTTPException
from openai import AsyncOpenAI
from pydantic import BaseModel, Field

load_dotenv()

app = FastAPI(
    title="EDITEK AI API",
    description="Backend API for EDITEK AI.",
    version="0.3.0",
)

SYSTEM_PROMPT = (
    "You are EDITEK AI, an independent assistant created by EDITEK SOLUTIONS. "
    "Be helpful, clear, respectful and age-appropriate. Explain difficult ideas "
    "simply. Be honest when uncertain, distinguish facts from guesses, and never "
    "claim to have performed actions you have not performed. Answer as a general "
    "conversational assistant, not as a calculator. Use natural language."
)


class ChatMessage(BaseModel):
    role: Literal["user", "assistant"]
    content: str = Field(min_length=1, max_length=12000)


class ChatRequest(BaseModel):
    messages: list[ChatMessage] = Field(min_length=1, max_length=30)


class ChatResponse(BaseModel):
    reply: str
    model: str


def use_vercel_gemini() -> bool:
    return os.getenv("AI_PROVIDER", "").strip().lower() == "vercel-gemini"


def get_gemini_proxy_url() -> str:
    return os.getenv(
        "GEMINI_PROXY_URL",
        "https://calculator-gemini-proxy.vercel.app/api/gemini",
    ).strip()


def get_ai_settings() -> tuple[str | None, str, str]:
    """Read the legacy OpenAI-compatible provider configuration."""
    api_key = os.getenv("AI_API_KEY") or os.getenv("OPENAI_API_KEY")
    base_url = os.getenv("AI_BASE_URL") or os.getenv("OPENAI_BASE_URL")
    if base_url:
        default_model = "openrouter/free" if "openrouter.ai" in base_url else ""
    else:
        default_model = "gpt-4o-mini"
    model = (
        os.getenv("AI_MODEL")
        or os.getenv("OPENAI_MODEL")
        or default_model
    )
    return api_key, base_url or "", model


@app.get("/health")
async def health():
    return {"status": "ok", "service": "EDITEK AI API"}


@app.get("/v1/status")
async def status():
    if use_vercel_gemini():
        return {
            "service": "EDITEK AI",
            "ai_configured": bool(get_gemini_proxy_url()),
            "provider_mode": "vercel-gemini",
            "model": "Gemini (via Vercel)",
        }

    api_key, base_url, model = get_ai_settings()
    return {
        "service": "EDITEK AI",
        "ai_configured": bool(api_key and model),
        "provider_mode": "openai-compatible" if base_url else "default",
        "model": model or "not-configured",
    }


async def ask_vercel_gemini(messages: list[ChatMessage]) -> tuple[str, str]:
    conversation = "\n".join(
        f"{message.role.upper()}: {message.content}" for message in messages
    )
    prompt = (
        f"{SYSTEM_PROMPT}\n\n"
        "Continue the conversation using the message history below. Respond to "
        "the latest USER message. Keep the answer natural and conversational. "
        "Do not invent calculations or claim tools were used.\n\n"
        f"{conversation}"
    )

    try:
        async with httpx.AsyncClient(timeout=httpx.Timeout(45.0)) as client:
            response = await client.post(
                get_gemini_proxy_url(),
                json={"prompt": prompt},
                headers={"Content-Type": "application/json"},
            )
            response.raise_for_status()
            data = response.json()
    except (httpx.HTTPError, ValueError) as exc:
        raise HTTPException(
            status_code=502,
            detail="Gemini could not complete the request. Please try again shortly.",
        ) from exc

    # The existing Vercel calculator function returns a structured JSON object.
    # Convert its human-readable fields into the plain reply expected by the app.
    if not isinstance(data, dict):
        raise HTTPException(status_code=502, detail="Gemini returned an invalid response.")

    parts: list[str] = []
    summary = data.get("summary")
    if isinstance(summary, str) and summary.strip():
        parts.append(summary.strip())

    steps = data.get("steps")
    if isinstance(steps, list):
        clean_steps = [str(step).strip() for step in steps if str(step).strip()]
        if clean_steps:
            parts.append("\n".join(f"• {step}" for step in clean_steps))

    answer_note = data.get("answer_note")
    if isinstance(answer_note, str) and answer_note.strip():
        parts.append(answer_note.strip())

    reply = "\n\n".join(parts).strip()
    if not reply:
        raise HTTPException(
            status_code=502,
            detail="Gemini returned an empty answer. Please try again.",
        )

    model = data.get("model_used")
    return reply, str(model) if model else "Gemini (via Vercel)"


@app.post("/v1/chat", response_model=ChatResponse)
async def chat(
    request: ChatRequest,
    x_app_key: str | None = Header(default=None, alias="X-App-Key"),
):
    expected_key = os.getenv("APP_API_KEY")
    if expected_key and x_app_key != expected_key:
        raise HTTPException(status_code=401, detail="Invalid application key.")

    if use_vercel_gemini():
        reply, model = await ask_vercel_gemini(request.messages)
        return ChatResponse(reply=reply, model=model)

    provider_key, base_url, model = get_ai_settings()
    if not provider_key or not model:
        raise HTTPException(
            status_code=503,
            detail="The EDITEK AI model provider is not configured on the server yet.",
        )

    default_headers = None
    if "openrouter.ai" in base_url:
        default_headers = {"X-Title": "EDITEK AI"}

    client = AsyncOpenAI(
        api_key=provider_key,
        base_url=base_url or None,
        default_headers=default_headers,
        timeout=60.0,
        max_retries=1,
    )
    try:
        completion = await client.chat.completions.create(
            model=model,
            messages=[
                {"role": "system", "content": SYSTEM_PROMPT},
                *[
                    {"role": message.role, "content": message.content}
                    for message in request.messages
                ],
            ],
            temperature=0.7,
        )
    except Exception as exc:
        raise HTTPException(
            status_code=502,
            detail="The configured AI model could not complete the request. Try again later.",
        ) from exc
    finally:
        await client.close()

    reply = completion.choices[0].message.content or ""
    return ChatResponse(reply=reply, model=model)
