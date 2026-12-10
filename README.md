# EDITEK AI

An EDITEK SOLUTIONS AI assistant with a Python API backend and a Flutter Android client.

## Layout
- `backend/` — FastAPI service that connects to an OpenAI-compatible model endpoint.
- `mobile/` — Flutter Android application.
- `.github/workflows/` — automated checks and APK builds.

## How the AI works
EDITEK AI owns its application code, system instructions, API, and Android experience. Its language-model brain can be supplied by an open-weight model hosted by an inference provider. This avoids requiring OpenAI's paid API, but the model is still hosted on another provider's computers; it is not trained or run on the BasicDeploy container.

The backend accepts these server-only settings:
- `AI_API_KEY` — secret key for the selected inference provider.
- `AI_BASE_URL` — OpenAI-compatible API base URL.
- `AI_MODEL` — model identifier supported by that provider.

For an initial free-model setup using OpenRouter:
- `AI_BASE_URL=https://openrouter.ai/api/v1`
- `AI_MODEL=openrouter/free`
- `AI_API_KEY=` — set privately on the server; never commit it.

OpenRouter's free models have request limits and availability can change. Its published free tier currently documents 50 requests per day for free accounts, with a 20 requests/minute cap for free model variants. Check the provider's current terms and limits before relying on it:
https://openrouter.ai/collections/free-models
https://openrouter.ai/pricing

A parent or guardian should handle any provider account setup and billing decisions. Do not put provider keys in Flutter, APK files, GitHub, screenshots, or chat messages.

The original `OPENAI_API_KEY`, `OPENAI_BASE_URL`, and `OPENAI_MODEL` variables remain supported for compatibility.

## Run locally
```bash
cd backend
pip install -r requirements.txt
uvicorn app.main:app --reload
```

API:
- `GET /health` — basic server health.
- `GET /v1/status` — reports whether model settings are present (never returns secrets).
- `POST /v1/chat` — sends a conversation to the configured model.

## Android APK
The **Android APK** workflow builds a debug APK on pushes to `main` affecting `mobile/`, or when manually started in GitHub Actions. Download artifact `editek-ai-debug-apk`.

## Hosting and security notes
GitHub stores source and builds the APK; it is not the AI server. BasicDeploy's current Free container allocation has 256 MB RAM, which is not enough to host a modern chat language model locally. The app therefore uses a remote model endpoint. Keep provider credentials on the server. Before public launch, add stronger user authentication, request limits, monitoring, privacy controls, and HTTPS hosting.
