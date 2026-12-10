import os
from typing import Literal

from dotenv import load_dotenv
from fastapi import FastAPI, Header, HTTPException
from openai import AsyncOpenAI
from pydantic import BaseModel, Field

load_dotenv()

app = FastAPI(title="EDITEK AI API", description="Backend API for EDITEK AI.", version="0.1.0")


class ChatMessage(BaseModel):
    role: Literal["user", "assistant"]
    content: str = Field(min_length=1, max_length=12000)


class ChatRequest(BaseModel):
    messages: list[ChatMessage] = Field(min_length=1, max_length=30)


class ChatResponse(BaseModel):
    reply: str
    model: str


@app.get("/health")
async def health():
    return {"status": "ok", "service": "EDITEK AI API"}


@app.post("/v1/chat", response_model=ChatResponse)
async def chat(request: ChatRequest, x_app_key: str | None = Header(default=None, alias="X-App-Key")):
    expected_key = os.getenv("APP_API_KEY")
    if expected_key and x_app_key != expected_key:
        raise HTTPException(status_code=401, detail="Invalid application key.")

    provider_key = os.getenv("OPENAI_API_KEY")
    if not provider_key:
        raise HTTPException(status_code=503, detail="AI provider is not configured on the server yet.")

    model = os.getenv("OPENAI_MODEL", "gpt-4o-mini")
    client = AsyncOpenAI(api_key=provider_key)
    try:
        completion = await client.chat.completions.create(
            model=model,
            messages=[
                {
                    "role": "system",
                    "content": (
                        "You are EDITEK AI, a helpful, clear and respectful general-purpose "
                        "assistant created by EDITEK SOLUTIONS. Be honest when uncertain. "
                        "Do not claim to have performed actions you have not performed."
                    ),
                },
                *[{"role": message.role, "content": message.content} for message in request.messages],
            ],
            temperature=0.7,
        )
    except Exception as exc:
        raise HTTPException(status_code=502, detail="The AI provider could not complete the request.") from exc

    reply = completion.choices[0].message.content or ""
    return ChatResponse(reply=reply, model=model)
