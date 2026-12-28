# AI Assistant & History Analysis (AI)

| | |
|---|---|
| Feature ID | `AI` |
| Status | 🟡 Implemented; the quality of real answers has not been evaluated |
| Open | **AI-NFR-05**: a check of at least 20 questions with the real model (§8) |
| Feature PRD | `CarCare_PRD_AIAssistant_v1.0.docx` (13/12/2026), based on main PRD V1.1 |
| Main PRD V1.2 | FR-025, FR-026, FR-031, US-07, US-10, SCR-10, G6, OQ-16 |
| Responsible | Lana Safadi |
| Code | `lib/features/assistant/`, shared AI layer `lib/shared/ai/` |
| Last checked | 23/12/2026 against commit `3125fcd` (documentation and code). Tests last run 22/12/2026 ([README.md](../README.md#tests)) |

Status legend: [README.md](../README.md#status-legend). The AI layer shared
with [Invoice Scanning](INV-invoice-scanning.md) is described in
[architecture.md §9](../architecture/architecture.md#9-ai).

The flow is tested with simulated AI. AI is enabled in `carcare-f449a`
([INV §6](INV-invoice-scanning.md#6-setup-and-operations)). The only recorded result of the
assistant path with the real model is one synthetic request (15/12/2026). The
prompt decisions in §7 mention answers seen in manual checks; those checks have
no test record.

## 1. Scope

**Included:** general car questions and questions about a chosen vehicle and
its history; SCR-10 with a disclaimer, an optional vehicle and the
conversation; answers marked as guidance, not a professional diagnosis; a
notice for safety or mechanical questions; history analysis (repeats, unusual
costs, observations, suggestions) with its basis; loading, failure and retry
with a 30 s limit; minimum data sent and nothing stored; entry from
Services, also without a vehicle.

**Not included:** comparison of two car models (FR-027, FR-028, cancelled in
main PRD V1.1); stored conversation history (OQ-16).

**Depends on:** the records of [GAR](GAR-my-garage.md),
[MNT](MNT-maintenance-log.md), [FUEL](FUEL-fuel-and-charging.md) and
[EXP](EXP-expenses.md), read through the cost ledger.

## 2. Screens

SCR-10 (W-10), `lib/features/assistant/presentation/assistant_screen.dart`;
entry in Services, `lib/app/shell/services_screen.dart`.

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

## 3. Implementation

| Area | Where |
|---|---|
| Data sent, answer and analysis models, strict JSON parsing | `lib/features/assistant/domain/assistant.dart` |
| Electricity totals sent with a question | `lib/features/assistant/domain/assistant_electricity.dart` |
| Prompts, response schemas (Gemini via the shared AI layer) | `lib/features/assistant/data/ai_car_assistant.dart` |
| Simulated answers for local runs | `lib/features/assistant/data/simulated_assistant.dart` |
| Conversation (memory only), vehicle context, requests, retry | `lib/features/assistant/application/assistant_controller.dart` |
| SCR-10 screen | `lib/features/assistant/presentation/assistant_screen.dart` |
| Entry in Services, with or without a vehicle (AI-FR-10) | `services_screen.dart` |
| Strings (HE/EN) | `app_he.arb`, `app_en.arb` (`assistant*`) |
| Shared AI layer: boolean schema added | `lib/shared/ai/` |

Reused from the shared AI layer: `AiService`, `GuardedAiService` (30 s
timeout, 10 requests per minute shared by all AI features, no content in logs),
`FirebaseAiService`, `SimulatedAiService`, `AiMessages`. Purposes:
`AiPurpose.assistant` and `AiPurpose.historyAnalysis`.

### 3.1 Language of the answers

- An answer uses the language of the question, not of the app. The app's
  language is used when the question has no words, and for a history analysis.
- When an answer contains letters of an alphabet that the request does not use,
  the request is sent once more and the better answer is kept. One question can
  therefore use two of the ten requests per minute.

### 3.2 Requirement handling

| Requirement | How |
|---|---|
| AI-FR-01 | General questions, and questions about the chosen vehicle and its history |
| AI-FR-02 | SCR-10 shows the disclaimer, the optional vehicle and the conversation |
| AI-FR-03 / NFR-13 | Guidance label on every answer; disclaimer; prompt rules |
| AI-FR-04 (no maintenance data) | Banner when the vehicle is chosen, note on each answer; the prompt is told to say the answer is general |
| AI-FR-05 (safety / mechanical) | The model returns `safetyConcern`; the app then shows a fixed notice: not a diagnosis, have it checked by a qualified mechanic. Prompt: never invent data, state uncertainty |
| AI-FR-06 | Analysis of maintenance records and costs (expenses, refuels, charges; maintenance costs not counted twice), basis shown |
| AI-FR-07 | No records: nothing sent, "not enough data". Fewer than 3 records: "limited, not a firm conclusion" banner; prompt asks for limitations and guidance-only suggestions |
| AI-FR-08 / G6 | Loading at once; 30 s timeout; clear message and retry (the same request, the question is not repeated); the rest of the app is unaffected. Tested with 24 requests incl. every failure type |
| AI-FR-09 | See §4 |
| AI-FR-10 | Tile in Services in every state; without an AI service it explains that the assistant is not available |

## 4. Data and security rules

Nothing is stored, so there are no Firestore collections or rules for this
feature.

What is sent (AI-FR-09): only make, model, year, odometer, vehicle type,
powertrain (hybrids) and the records' date, type, odometer, cost, description,
and other costs' date, category, amount. With a question about an electric or
plug-in hybrid vehicle also the electricity totals of D10. Never the battery
capacity, home tariff, charging time, location or battery level, plate, ids,
expense notes, photos or account data. The conversation is kept in memory only
(the last 3 exchanges are sent as context) and discarded when the screen
closes; nothing is stored in Firestore; logs carry purpose and failure type
only; there is no API key in the app.

## 5. Tests

Current files (run 22/12/2026): `assistant_domain_test.dart` 52 passed,
`assistant_flow_test.dart` 13 passed, `test/shared/ai_test.dart` 14 passed.
Whole suite: [README.md](../README.md#tests).

Results recorded on 14/12/2026:

| Level | File | Result |
|---|---|---|
| Unit – data sent, parsing, prompts, simulator, controller, G6, logs | `test/features/assistant/assistant_domain_test.dart` | 25 passed |
| Widget – full flow, states, HE/RTL, small phone, 2× text, a11y | `test/features/assistant/assistant_flow_test.dart` | 10 passed |
| Shared AI (boolean schema) | `test/shared/ai_test.dart` | 12 passed |
| Whole suite | `flutter test` | 716 passed |
| **Real Gemini** (opt-in, real project), 15/12/2026 | `integration_test/gemini_smoke_test.dart` | 1 passed on an Android emulator: one synthetic text request (`AiPurpose.assistant`), `gemini-3.5-flash-lite` |

All rows except "Real Gemini" use simulated AI or fakes. No rules change:
nothing is stored.

Local manual run: `USE_AI_SIMULATOR=true`
([environments.md](../architecture/environments.md#running)). The simulator
answers from the request: general vs vehicle answers, safety words (brakes,
smoke, warning light, …), repeats and costs above twice the typical amount.

## 6. Setup and operations

The assistant uses the AI setup of the project (Firebase AI Logic, App Check,
`aiModel`), described in [INV §6](INV-invoice-scanning.md#6-setup-and-operations) and
[environments.md](../architecture/environments.md). It is hidden when the build
has no AI model (D6).

## 7. Decisions

Please confirm.

| # | Decision | Why |
|---|---|---|
| D1 | No vehicle is chosen by default | Data minimisation (AI-FR-09); one tap to choose |
| D2 | An analysis with no records makes no AI call | AI-FR-07: no conclusion without data; saves quota |
| D3 | "Limited" below 3 records | PRD: few data = limited conclusion; the threshold is a proposal |
| D4 | The basis is computed by the app, not taken from the model | It is always correct (AI-FR-06, NFR-13) |
| D5 | At most 60 maintenance records and 120 other costs (newest; at most 60 of them refuels and charges, so daily charging does not push out the rest), descriptions ≤ 200 characters | Request size and free-tier limits |
| D6 | The assistant is hidden when the build has no AI (`aiModel: ''`); shown since AI was enabled on 15/12/2026 | Same as Invoice Scanning |
| D7 | Only active vehicles can be chosen | Archived vehicles are read-only history; can be added if wanted |
| D8 | Cost totals (overall, per year, per recent 24 months, per category) are computed by the app in agorot from the whole cost ledger and sent as `totals`; the model must quote them and never calculate amounts | In QA, Gemini added 2026 maintenance up to ₪3,895.30 instead of ₪3,795.30. A figure that is not in `totals` (e.g. an average) is answered as "not available" |
| D9 | A question bubble takes the direction of its own text (first strong letter, like HTML `dir="auto"`) | An English question in the Hebrew UI showed its "?" at the wrong end |
| D10 | With a question, the app also sends electricity totals it calculated: number of charges, total kWh, kWh per month (12 newest), and the latest and average kWh/100 km (electric) or the estimated cost per 100 km (plug-in hybrid) | Approved 22/12/2026. Totals only (AI-FR-09). The history analysis does not get them: the PRD bases it on maintenance and expense records, so it gets charging only as costs |

## 8. Known limitations

- Real Gemini is reachable (one synthetic request, 15/12/2026), but the
  assistant screen and history analysis have no recorded run against it on a
  device. App Check is enforced for Firebase AI Logic (15/12/2026), and the
  invoice Test 01 passed with it on ([INV §5.1](INV-invoice-scanning.md#51-acceptance-test-01--real-gemini-invoice-scan-15122026), [§6](INV-invoice-scanning.md#6-setup-and-operations)).
- AI-NFR-05: the 20-question check of real answers (incl. questions
  without data) needs the real model.
- The prompts are in English. The quality of Hebrew answers has not been
  measured.
- Answers about electricity use have been tested only with simulated AI.
- The conversation is lost when leaving the screen (by design, OQ-16).
- The safety notice depends on the model marking the question as
  safety-related (AI-FR-05).
- Release builds cannot use AI until Play Integrity is set up
  ([INV §6](INV-invoice-scanning.md#6-setup-and-operations)).

## 9. Requirement status (PRD v1.0)

### 9.1 Functional requirements

| Requirement | Status | Notes |
|---|---|---|
| AI-FR-01 General and personal questions | ✅ | Real answers not evaluated |
| AI-FR-02 Disclaimer, optional vehicle, conversation | ✅ | |
| AI-FR-03 Marked as guidance | ✅ | |
| AI-FR-04 No maintenance data | ✅ | |
| AI-FR-05 Safety or mechanical question | ✅ | The notice depends on the model marking the question as safety-related |
| AI-FR-06 History analysis with its basis | ✅ | Real analyses not evaluated |
| AI-FR-07 Limited data, guidance only | ✅ | |
| AI-FR-08 Loading, failure, retry, 30 s | ✅ | |
| AI-FR-09 Minimum data, nothing stored or logged | ✅ | |
| AI-FR-10 Entry from the dashboard, also without a vehicle | ✅ | In Services since 23/12/2026 (D-15) |

### 9.2 Acceptance criteria

| Criteria | Status | Notes |
|---|---|---|
| AI-AC-01 – AI-AC-11 | ✅ | Automated tests with simulated AI, or code review |

### 9.3 Non-functional requirements

| Requirement | Status | Notes |
|---|---|---|
| AI-NFR-01 Loading at once, 30 s | ✅ | |
| AI-NFR-02 TLS, no AI key in the app | ✅ | Gemini key stays on Firebase's servers |
| AI-NFR-03 Minimum data, no stored conversation, no conversation text in logs | ✅ | §4 |
| AI-NFR-04 AI failure does not affect the rest of the app | ✅ | Simulated failures |
| AI-NFR-05 20-question check of real answers (NFR-13) | Open | Needs the real model |
| AI-NFR-06 G6: every request ends in an answer or a clear failure | ✅ | 24 requests incl. every failure type, simulated AI |
| AI-NFR-07 Error handling without internal details | ✅ | |
| AI-NFR-08 Localization | ✅ | Hebrew/RTL and English widget tests; prompts are in English (§8) |

PRD ↔ code differences: [prd-status.md](../prd-status.md).
