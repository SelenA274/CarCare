# F8 – AI Assistant and History Analysis (AI)

Status: **implemented; AI enabled in `carcare-f449a`** (15/12/2026). The
flow is tested locally with simulated AI (14/12/2026). The real Gemini
path (same Firebase AI Logic setup as F7, `docs/f7-invoice-scanning.md`
§6) is verified by one synthetic request only; assistant answers and
history analysis from the real model have not been checked yet (§4).

Source: `docs/CarCare_PRD_AIAssistant_v1.0.docx` (AI-FR-01 … 10), master PRD
v1.1 (FR-025, FR-026, FR-031, US-07, US-10, SCR-10, W-10, §10, §11, OQ-16).

## 1. What was built

| Area | Where |
|---|---|
| Data sent, answer and analysis models, strict JSON parsing | `lib/features/assistant/domain/assistant.dart` |
| Prompts, response schemas (Gemini via the shared AI layer) | `lib/features/assistant/data/ai_car_assistant.dart` |
| Simulated answers for local runs | `lib/features/assistant/data/simulated_assistant.dart` |
| Conversation (memory only), vehicle context, requests, retry | `lib/features/assistant/application/assistant_controller.dart` |
| SCR-10 screen | `lib/features/assistant/presentation/assistant_screen.dart` |
| Dashboard entry, with or without a vehicle (AI-FR-10) | `dashboard_screen.dart` |
| Strings (HE/EN) | `app_he.arb`, `app_en.arb` (`assistant*`, `dashboardAssistant*`) |
| Shared AI layer: boolean schema added | `lib/shared/ai/` |

Reused from F7: `AiService`, `GuardedAiService` (30 s timeout, 10 requests
per minute shared by all AI features, no content in logs),
`FirebaseAiService`, `SimulatedAiService`, `AiMessages`.

### Screen (SCR-10, W-10)

- Disclaimer: AI (Google Gemini), guidance only, not a professional
  diagnosis; what is sent; the conversation isn't saved.
- Vehicle for context (optional, default none, so nothing about a vehicle
  is sent unless the user chooses it).
- Conversation: questions, answers, analyses. Every answer carries the label
  "AI guidance · not a professional diagnosis" and **what it is based on**,
  worked out by the app: general knowledge, or the vehicle, the number of
  maintenance records and other costs, and their period.
- "Analyse history" (needs a vehicle): repeats, unusual costs,
  observations, suggestions (guidance only), and the model's limitations.
- States: loading at once; "no maintenance records → general answers";
  "not enough data"; failure with "Try again"; records loading/failure.

### Requirement handling

| Requirement | How |
|---|---|
| AI-FR-03 / NFR-13 | Guidance label on every answer; disclaimer; prompt rules |
| AI-FR-04 (no maintenance data) | Banner when the vehicle is chosen, note on each answer; the prompt is told to say the answer is general |
| AI-FR-05 (safety / mechanical) | The model returns `safetyConcern`; the app then shows a fixed notice: not a diagnosis, have it checked by a qualified mechanic. Prompt: never invent data, state uncertainty |
| AI-FR-06 | Analysis of maintenance records and costs (expenses, refuels; maintenance costs not counted twice), basis shown |
| AI-FR-07 | No records: nothing sent, "not enough data". Fewer than 3 records: "limited, not a firm conclusion" banner; prompt asks for limitations and guidance-only suggestions |
| AI-FR-08 / G6 | Loading at once; 30 s timeout; clear message and retry (the same request, the question is not repeated); the rest of the app is unaffected. Tested with 24 requests incl. every failure type |
| AI-FR-09 | Only make, model, year, odometer, fuel type and the records' date, type, odometer, cost, description, and other costs' date, category, amount. Never the plate, ids, expense notes, photos or account data. Conversation in memory only (last 3 exchanges sent as context), discarded when the screen closes; nothing stored in Firestore; logs carry purpose and failure type only; no API key in the app |
| AI-FR-10 | Dashboard card in every state (shown when the build has an AI service) |

## 2. Decisions (please confirm)

| # | Decision | Why |
|---|---|---|
| D1 | No vehicle is chosen by default | Data minimisation (AI-FR-09); one tap to choose |
| D2 | An analysis with no records makes no AI call | AI-FR-07: no conclusion without data; saves quota |
| D3 | "Limited" below 3 records | PRD: few data = limited conclusion; the threshold is a proposal |
| D4 | The basis is computed by the app, not taken from the model | It is always correct (AI-FR-06, NFR-13) |
| D5 | At most 60 maintenance records and 120 other costs (newest), descriptions ≤ 200 characters | Request size and free-tier limits |
| D6 | The assistant is hidden when the build has no AI (`aiModel: ''`); shown since AI was enabled on 15/12/2026 | Same as F7 |
| D7 | Only active vehicles can be chosen | Archived vehicles are read-only history; can be added if wanted |
| D8 | Cost totals (overall, per year, per recent 24 months, per category) are computed by the app in agorot from the whole cost ledger and sent as `totals`; the model must quote them and never calculate amounts | In QA, Gemini added 2026 maintenance up to ₪3,895.30 instead of ₪3,795.30. A figure that is not in `totals` (e.g. an average) is answered as "not available" |
| D9 | A question bubble takes the direction of its own text (first strong letter, like HTML `dir="auto"`) | An English question in the Hebrew UI showed its "?" at the wrong end |

## 3. Tests (14/12/2026)

| Level | File | Result |
|---|---|---|
| Unit – data sent, parsing, prompts, simulator, controller, G6, logs | `test/features/assistant/assistant_domain_test.dart` | 25 passed |
| Widget – full flow, states, HE/RTL, small phone, 2× text, a11y | `test/features/assistant/assistant_flow_test.dart` | 10 passed |
| Shared AI (boolean schema) | `test/shared/ai_test.dart` | 12 passed |
| Whole suite | `flutter test` | 716 passed |
| **Real Gemini** (opt-in, real project), 15/12/2026 | `integration_test/gemini_smoke_test.dart` | 1 passed on an Android emulator: one synthetic text request (`AiPurpose.assistant`), `gemini-3.5-flash-lite` |

All rows except "Real Gemini" use simulated AI or fakes. No rules change:
nothing is stored.

Local manual run: `USE_AI_SIMULATOR=true` (see `docs/environments.md`). The
simulator answers from the request: general vs vehicle answers, safety
words (brakes, smoke, warning light, …), repeats and costs above twice the
typical amount.

## 4. Still needed / limitations

- Real Gemini reachable (one synthetic request, 15/12/2026), but the
  assistant screen and history analysis have not been run against it on a
  device. App Check is enforced for Firebase AI Logic (15/12/2026, F7 §6),
  and F7 Test 01 passed with it on (F7 §5.1).
- AI-NFR-05: the 20-question check of real answers (incl. questions
  without data) needs the real model.
- Prompts are in English with "answer in Hebrew/English"; Hebrew answer
  quality not measured.
- The conversation is lost when leaving the screen (by design, OQ-16).
