import os
from typing import Literal

from dotenv import load_dotenv
from fastapi import FastAPI, Header, HTTPException, Request
from openai import AsyncOpenAI
from pydantic import BaseModel, Field

load_dotenv()

app = FastAPI(
    title="EDITEK AI API",
    description="Backend API for EDITEK AI.",
    version="0.2.0",
)


class ChatMessage(BaseModel):
    role: Literal["user", "assistant"]
    content: str = Field(min_length=1, max_length=12000)


class ChatRequest(BaseModel):
    messages: list[ChatMessage] = Field(min_length=1, max_length=30)


class ChatResponse(BaseModel):
    reply: str
    model: str


def get_ai_settings() -> tuple[str | None, str, str]:
    """Read an OpenAI-compatible provider configuration.

    AI_API_KEY / AI_BASE_URL / AI_MODEL work with open-model hosts such as
    OpenRouter. The OPENAI_* names remain supported for backwards
    compatibility with the first EDITEK AI prototype.
    """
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
    api_key, base_url, model = get_ai_settings()
    return {
        "service": "EDITEK AI",
        "ai_configured": bool(api_key and model),
        "provider_mode": "openai-compatible" if base_url else "default",
        "model": model or "not-configured",
    }


@app.post("/v1/chat", response_model=ChatResponse)
async def chat(
    request: ChatRequest,
    http_request: Request,
    x_app_key: str | None = Header(default=None, alias="X-App-Key"),
):
    expected_key = os.getenv("APP_API_KEY")
    if expected_key and x_app_key != expected_key:
        raise HTTPException(status_code=401, detail="Invalid application key.")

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
                {
                    "role": "system",
                    "content": (
                        "You are EDITEK AI, an independent assistant created by "
                        "EDITEK SOLUTIONS. Be helpful, clear, respectful and "
                        "age-appropriate. Explain difficult ideas simply. Be "
                        "honest when uncertain, distinguish facts from guesses, "
                        "and never claim to have performed actions you have not "
                        "performed."
                    ),
                },
                *[
                    {"role": message.role, "content": message.content}
                    for message in request.messages
                ],
            ],
            temperature=0.7,
        )
    except Exception as exc:
        # Keep provider details and credentials out of the public response.
        raise HTTPException(
            status_code=502,
            detail="The configured AI model could not complete the request. Try again later.",
        ) from exc
    finally:
        await client.close()

    reply = completion.choices[0].message.content or ""
    return ChatResponse(reply=reply, model=model)
