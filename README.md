# EDITEK AI

An EDITEK SOLUTIONS AI assistant with a Python API backend and a Flutter Android client.

## Layout
- `backend/` — FastAPI service that connects to an OpenAI-compatible model endpoint.
- `mobile/` — Flutter Android application.
- `.github/workflows/` — automated checks and APK builds.

## How the AI works
EDITEK AI owns its application code, system instructions, API, and Android experience. Its language-model brain is supplied by a model hosted by an inference provider. The model runs on the provider's computers, not inside the BasicDeploy container.

The backend accepts these server-only settings:
- `AI_API_KEY` — secret key for the selected inference provider.
- `AI_BASE_URL` — OpenAI-compatible API base URL.
- `AI_MODEL` — model identifier supported by that provider.

## Current provider: Groq
The project is configured to use Groq's OpenAI-compatible API with the `openai/gpt-oss-20b` model:

- `AI_BASE_URL=https://api.groq.com/openai/v1`
- `AI_MODEL=openai/gpt-oss-20b`
- `AI_API_KEY=` — set privately on the server; never commit it.

Groq API documentation:
- https://console.groq.com/docs/quickstart
- https://console.groq.com/docs/models

Groq account eligibility, model availability, usage limits, and pricing are controlled by Groq and may change. Check the current terms and pricing before enabling the service. A parent or guardian must review and manage provider account setup and any billing decisions where required by the provider's terms.

**Security:** Never put provider keys in Flutter, APK files, GitHub, screenshots, or chat messages. Keep credentials only in the backend server's private environment.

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
