# GatiMitra — Standing Engineering Rules

GatiMitra is a mobile-first Flutter Web PWA + Android-ready preventive wellness app for Indian seniors and caregivers, backed by a custom Python FastAPI + SQLite API (`backend/`).

## 1. Platform & Layout
- Target **Flutter 3.50.4 / Dart 3.14.4**.
- Use a **mobile-first responsive layout**: render inside a centered `maxWidth: 480px` frame on desktop browsers and full-bleed on phones.
- Use `package:material_ui/material_ui.dart` consistently with the project template.

## 2. Architecture, State, Routing & API
- **State management:** `flutter_riverpod`.
- **Routing:** `go_router`.
- **API client:** `http` pointing to the custom FastAPI backend.
  - Default base URL: `http://127.0.0.1:8000`
  - Overridable at build/run time via `--dart-define=API_BASE_URL=<url>` (`lib/core/config/api_config.dart`).
- **No Firebase or Supabase.** All persistence and API endpoints live in `backend/` (FastAPI + SQLite).

## 3. Pose Estimation (`mediapipe_vision`)
- Use `mediapipe_vision` for both **Web** and **Android** pose estimation.
- **CRITICAL (Android):** Always initialize `PoseLandmarker` with the **CPU delegate** on Android. Never use the GPU delegate in MediaPipe `1.2.3`.
- Configure models via `hooks.user_defines.mediapipe_vision.models: [pose_landmarker]` and include `assets/mediapipe/` in `pubspec.yaml`.

## 4. Privacy-First (DPDP Readiness)
- Raw camera frames are processed **strictly in RAM** on the client and **discarded immediately**.
- Never upload, persist, or cache raw video, frames, or images of users.
- Only **numeric metrics** (e.g., gait cadence, stride variance, dual-task cost, scores) and **explicit consent logs** are sent to FastAPI / SQLite.

## 5. Wellness Copy Rule (CDSCO 2026 MDSW Safe)
- GatiMitra is a **preventive wellness tool**, not a medical diagnostic device.
- **NEVER** use diagnostic or predictive clinical claims such as:
  - "dementia detected"
  - "diagnosis" / "diagnosed"
  - "fall predictor" / "predicts falls"
- **DO** use wellness-safe terminology:
  - "Mobility & Cognitive Wellness Index"
  - "baseline trend"
  - "share with your doctor"

## 6. Accessibility & Localization
- **Typography:** Minimum `18sp` body font size across all screens.
- **Contrast:** High-contrast, warm, senior-friendly color palette (WCAG AA/AAA oriented).
- **Touch targets:** Minimum `56dp` tap target height/size for all interactive controls.
- **Localization:** Structure UI strings and localization keys ready for:
  - English (`en`)
  - Hindi (`hi`)
  - Marathi (`mr`)
