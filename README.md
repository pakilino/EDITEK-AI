# EDITEK AI

An EDITEK SOLUTIONS AI assistant with a Python API backend and a Flutter Android client.

## Layout
- `backend/` — FastAPI service that securely calls an AI model provider.
- `mobile/` — Flutter Android application.
- `.github/workflows/` — automated checks and APK builds.

## Status
Initial scaffold. A model-provider API key and a deployed backend URL are still required for live AI conversations.

## Backend configuration
Set these variables on the server:
- `OPENAI_API_KEY` — secret provider API key.
- `OPENAI_MODEL` — model identifier available to your API account (default: `gpt-4o-mini`).
- `APP_API_KEY` — optional request key.
- `CORS_ORIGINS` — optional comma-separated browser origins.

Run locally:
```bash
cd backend
pip install -r requirements.txt
uvicorn app.main:app --reload
```

API: `GET /health`, `POST /v1/chat`.

## Android APK
The **Android APK** workflow builds a debug APK on pushes to `main` affecting `mobile/`, or when manually started in GitHub Actions. Download artifact `editek-ai-debug-apk`.

## Important
GitHub stores source and builds the APK; GitHub itself is not the AI server. Never put provider secrets in Flutter or commit them. Before public launch, add user authentication, request limits, monitoring, privacy controls, and HTTPS hosting.
