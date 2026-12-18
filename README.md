# Ferbos Survey Tool

A full-stack field survey and project management application built with **Flutter** and a **Dart (Shelf) + PostgreSQL** REST API backend.

## Features

- **Project & Pipeline Management** — Browse, create, and track projects across workflow stages (`home_screen`, `project_list_page`, `pipeline`).
- **Multi-Step Field Survey** — Guided pre-survey and survey flow with step progress tracking (`presurvey`, `presurvey2`, `presurvey3`, `survey`, `step_progress_bar`) for capturing rooms, floors, and components.
- **Rich-Text Field Notes** — Create and edit formatted notes with checklists and project tags (`flutter_quill`).
- **AI & Multimodal Capture**
  - **Gemini 2.5 Pro** integration for AI-assisted processing (`http` + `flutter_dotenv`).
  - **OCR** using Google ML Kit text recognition (`google_mlkit_text_recognition`).
  - **Speech-to-text** dictation (`speech_to_text`).
  - **Audio, image, and video** capture/playback (`record`, `flutter_sound`, `audioplayers`, `image_picker`, `video_player`, `file_picker`).
- **Backend Sync** — Connects to Odoo endpoints and a companion PostgreSQL-backed Dart REST API.

## Tech Stack

- **Mobile / Client (`app/`):** Flutter, Dart, `http`, `flutter_dotenv`, `flutter_quill`, `google_mlkit_text_recognition`, `speech_to_text`, `record`, `flutter_sound`, `audioplayers`, `image_picker`, `video_player`
- **Backend (`server/`):** Dart, `shelf`, `shelf_router`, `shelf_cors_headers`, `postgres`
- **Database & Integrations:** PostgreSQL, Gemini 2.5 Pro API, Odoo API

## Repository Structure

```text
ferbos-survey-tool/
├── app/       # Flutter client application
└── server/    # Dart Shelf + PostgreSQL REST API
```

## API Endpoints (`server/bin/server.dart`)

- `GET /notes` — List notes
- `POST /notes` — Create a note
- `PUT /notes/<id>` — Update a note
- `DELETE /notes/<id>` — Delete a note
- `GET /projects` — List projects
- `POST /projects` — Create a project
- `PUT /projects/<id>` — Update a project and its rooms
- `DELETE /projects/<id>` — Delete a project (cascades to rooms)

## Getting Started

### 1. Run the Backend (`server/`)

Configure PostgreSQL credentials via environment variables (or update defaults):

```bash
cd server
dart pub get
export DB_HOST=localhost
export DB_PORT=5432
export DB_NAME=ferbos_db
export DB_USER=postgres
export DB_PASSWORD=your_password
dart run bin/server.dart
```

The server listens on `http://localhost:8080` (`http://10.0.2.2:8080` from Android emulator).

### 2. Run the Flutter App (`app/`)

```bash
cd app
cp .env.example .env
# Add your Gemini API key to app/.env
flutter pub get
flutter run
```

> **Note:** Update the `OdooAuth` placeholder credentials in `app/lib/screens/` (`pipeline.dart`, `project_list_page.dart`, `note_screen.dart`) if connecting to a local Odoo instance on port `8069`.
