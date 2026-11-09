<div align="center">

<img src="images/athrion-logo.png" alt="Athrion" width="420">

# Athrion: technical deep dive

*How the app is built, how every model computes its numbers, and how the backend fits in.*

[← Back to the README](../README.md)

</div>

---

**Contents**

1. [Design principles](#1-design-principles)
2. [Architecture](#2-architecture)
3. [Startup sequence](#3-startup-sequence)
4. [State & reactivity](#4-state--reactivity)
5. [Backend (Supabase)](#5-backend-supabase)
6. [External APIs](#6-external-apis)
7. [Local storage (Hive)](#7-local-storage-hive)
8. [The workout pipeline](#8-the-workout-pipeline)
9. [The models](#9-the-models): [1RM](#91-estimated-1-rep-max) · [Recovery](#92-muscle-recovery) · [Balance](#93-strength-balance) · [Volume](#94-training-volume-effective-sets) · [Measurements & calibration](#95-body-measurements--calibration) · [Graphs](#96-graph-series)
10. [Feature internals](#10-feature-internals)
11. [Testing](#11-testing)
12. [Security & privacy](#12-security--privacy)
13. [Extending the app](#13-extending-the-app)
14. [Known limitations & roadmap](#14-known-limitations--roadmap)

> **Naming.** *Athrion* is the product name. The Flutter project lives in `main_build/` and still uses the original codename **Corely** (`CorelyApp`, `CorelyColors`, the chat persona *Corely AI*). All paths below are relative to `main_build/`.

---

## 1. Design principles

| Principle | What it means in the code |
|---|---|
| **Offline-first** | Training data (workouts, sets, weigh-ins, measurements, recovery, XP claims) is written to on-device **Hive** boxes and read synchronously, so every graph renders instantly and the app works with no network. |
| **Cloud for identity and shared content** | **Supabase** handles authentication, the user profile, the curated plan library, saved plans and the achievement catalog. |
| **Deterministic models first** | 1RM, recovery, strength balance, training volume and calibration are pure Dart functions with no network and no randomness, covered by unit tests. |
| **AI is advisory and bounded** | Gemini writes plans, tips and recovery *adjustments*. Its output is schema-constrained JSON and is clamped (recovery ±20 points) before it touches any number. |
| **Store raw data, derive the rest** | Each set is stored as reps, kg and RPE, so models can be retuned later without migrating data. |
| **Tunable constants in one place** | Every threshold sits as a named constant at the top of its model file. |

---

## 2. Architecture

```mermaid
flowchart TB
    subgraph Views["Views (lib/Views)"]
        direction LR
        Home["Home"]
        Workout["Workout<br/>library · editor · training mode"]
        Stats["Stats<br/>graphs · Fitness Overview · athlete"]
        Nutrition["Nutrition<br/>food search · water"]
        Chat["AI chat"]
        Auth["Auth · onboarding · settings"]
    end

    subgraph Services["Services & models (lib/data, lib/Models)"]
        direction LR
        DTS["DailyTrackingService<br/>workouts · 1RM · calories · streak"]
        MRS["MuscleRecoveryService"]
        MB["muscle_balance"]
        TS["training_stimulus<br/>volume · calibration · confidence"]
        BMS["BodyMeasurementService"]
        WLS["WeightLogService"]
        ACH["AchievementService<br/>XP · levels"]
        AI["GeminiClient · RecoveryAiService<br/>TipOfTheDayService · ExerciseGuideService"]
        PLAN["LocalPlanService · PlanShareService<br/>weekly_schedule"]
        EX["ExerciseCacheService"]
        STEP["StepCounterService"]
        SB["SupabaseService"]
        UP["UserProvider"]
    end

    subgraph Storage["On-device"]
        Hive[("Hive boxes")]
    end

    subgraph Cloud["Cloud"]
        SupaAuth["Supabase Auth"]
        SupaDB[("Supabase Postgres")]
        Gemini["Gemini API"]
        OFF["Open Food Facts"]
        Wger["wger API"]
    end

    Views --> Services
    DTS & MRS & BMS & WLS & ACH & PLAN & EX & STEP --> Hive
    MB & TS --> DTS
    TS --> BMS
    SB --> SupaAuth & SupaDB
    ACH --> SupaDB
    PLAN --> SB
    UP --> SB
    AI --> Gemini
    Nutrition --> OFF
    EX --> Wger
```

**Layers**

- **Views** (`lib/Views/**`) are stateful widgets with no state-management framework. A `PageView` shell (`home_page.dart`) hosts the four tabs, Home · Workout · Stats · Nutrition, and keeps each one alive.
- **Services** (`lib/data/**`) are static classes. Each owns its Hive box, exposes synchronous reads and async writes, and broadcasts changes through a `ValueNotifier<int>`.
- **Models** (`lib/Models/**`) are plain data classes and enums: `MuscleGroup` with its SVG ids, `ExerciseMuscleResolver`, `AchievementDef`, `UserProfile`, `FoodItem`…
- **Pure model files** (`muscle_balance.dart`, `training_stimulus.dart`, the analysis half of `body_measurement_service.dart`, `progress_stats.dart`) take plain lists and return results, which makes them trivially testable.

---

## 3. Startup sequence

```mermaid
sequenceDiagram
    autonumber
    participant M as main()
    participant Env as AppEnvironment
    participant H as Hive
    participant S as Supabase
    participant Svc as Services
    participant Clean as SampleDataCleanup
    participant A as AchievementService
    participant UI as CorelyApp

    M->>Env: load .env (bundled asset)
    M->>H: Hive.initFlutter()
    M->>S: Supabase.initialize(url, anonKey) + open config/profile/weight boxes
    M->>Svc: init LocalPlan · ExerciseCache · ExerciseGuide · WorkoutProgress<br/>DailyTracking · MuscleRecovery · BodyMeasurement · WeightLog
    M->>Clean: run(): delete sample data left by old dev builds
    M->>Svc: init TipOfTheDay · ChallengeClaim
    M->>A: init(): load cached catalog, evaluate(announce: false)
    Note over A: Silent first pass, so existing history<br/>never triggers a level-up pop-up
    opt sample workouts were removed
        M->>A: revokeUnearned()
    end
    M->>Svc: init Avatar · StepCounter
    M->>UI: runApp()
    UI->>UI: LoadingPage: session? → /home : /welcome
```

`DailyTrackingService.init` also rolls the tracking day over and refreshes the **app-open streak**. `AchievementService.init` starts a background `refreshCatalog()` from Supabase that never blocks startup.

`SampleDataCleanup` exists because earlier development builds generated sample history tagged `mock: true`. It deletes only that tagged data, and the recovery states its sessions set. If sample workouts were removed, `AchievementService.revokeUnearned()` then drops achievements that only the sample history had earned. On a device that never ran those builds it does nothing.

---

## 4. State & reactivity

There is no Provider, Bloc or Riverpod. Reactivity is built from three small primitives.

| Primitive | Where | Used for |
|---|---|---|
| `ValueNotifier<int>` "change counters" | `DailyTrackingService.workoutsChanged`, `MuscleRecoveryService.changes`, `BodyMeasurementService.changes`, `WeightLogService.changes`, `AchievementService.changes`, `ChallengeClaimService.changes`, `LocalPlanService.plansChanged` | Widgets add a listener (or use `ListenableBuilder` / `Listenable.merge`) and re-read the service synchronously when the counter bumps. |
| `ChangeNotifier` singletons | `UserProvider.instance` (profile + onboarding draft), `ThemeProvider` exposed through `ThemeScope` (an `InheritedNotifier`) | Profile-dependent UI and the light/dark theme. |
| Broadcast `Stream`s | `AchievementService.unlockedStream`, `levelUpStream` | The shell listens once and shows unlock toasts and the `LevelUpOverlay` above any page. |

Theming uses a `ThemeExtension` called `CorelyColors` (background, surface, surfaceRaised, border, accent, text tiers…), read anywhere with `context.colors`.

The anatomy silhouette (`AnatomyView`) **recolours SVGs at runtime**:

1. Load `face.svg` / `back.svg` (light or dark variant).
2. Recolour outline strokes.
3. Parse the SVG as XML.
4. Set `fill` on each muscle's element ids, including nested groups.

The results are cached under a key built from the view mode, the theme colours and the per-muscle colour signature, so an SVG is only rebuilt when something visible changed. The other two views are pre-warmed, which makes switching between Recovery, Strength and Volume instant. A one-minute timer re-checks the colours because recovery rises with time.

---

## 5. Backend (Supabase)

### Authentication

| Flow | Implementation |
|---|---|
| Email + password sign-up | `auth.signUp(email, password, data: metadata)`. The onboarding answers travel in the auth **user metadata**, so the profile can be rebuilt even when email confirmation delays the first session (`createCurrentUserProfileFromAuthMetadata`). |
| Sign-in | `auth.signInWithPassword` |
| Google | `auth.signInWithOAuth(OAuthProvider.google)` |
| Password reset | `auth.resetPasswordForEmail` |
| Routing | `LoadingPage` sends users with a current session to `/home` and everyone else to `/welcome`. |

### Schema

```mermaid
erDiagram
    AUTH_USERS ||--o| USER_PROFILES : "user_id"
    USER_PROFILES {
        uuid user_id PK
        text email
        text first_name
        text last_name
        text gender
        int age
        date date_of_birth
        float weight
        float height
        text weight_unit "kg | lbs"
        text height_unit "cm | ft-in"
        text goal
        int training_days_per_week
        timestamptz created_at
        timestamptz updated_at
    }
    WORKOUT_PLANS {
        text title UK
        text duration
        text exercises
        int difficulty "1–4"
        text category "strength | hypertrophy | cardio | calisthenics"
        text description
        jsonb days "day_1: name, exercises"
        jsonb day_exercises
        jsonb day_names
        jsonb selected_days
        text image_asset
        text credit
        text credit_url
        bool is_active
        int sort_order
    }
    USER_SAVED_PLANS {
        uuid id PK
        text device_id
        text title
        jsonb day_exercises
        jsonb day_names
        jsonb selected_days
        text source "custom | shared | ai_generated"
        text ai_raw_text
        timestamptz created_at
    }
    ACHIEVEMENTS {
        text id PK
        text title
        text description
        text metric "one of kAchievementMetrics"
        int target
        int xp
        text icon
        text color
        bool show_as_percent
        int sort_order
        bool active
    }
```

| Table | Read / written by | Notes |
|---|---|---|
| `user_profiles` | `SupabaseService.createUserProfile` / `getUserProfile` / `updateUserProfile` | Upsert on `user_id`. Every successful read or write is mirrored to the `user_profile_cache` Hive box for offline use. RLS should restrict rows to `auth.uid() = user_id`. |
| `workout_plans` | `getSuggestedPlans()` | The curated library (`is_active`, ordered by `sort_order`). `seedSuggestedPlansToDb()` can upsert the built-in `kSuggestedPlans` by title. Two `days` formats are parsed: a legacy list and a `{day_1: {name, exercises: [{name, sets, reps, rest}]}}` map. |
| `user_saved_plans` | `LocalPlanService.savePlan` → `SupabaseService.saveUserPlan` | Plans are saved to Hive first, then synced in the background; the returned row id is written back to Hive. Rows are keyed by a random **device id** stored in `app_config`. |
| `achievements` | `AchievementService.refreshCatalog()` | Created by [`supabase/migrations/20261028000000_achievements.sql`](../main_build/supabase/migrations/20261028000000_achievements.sql) with RLS that allows **read-only** access for `anon` and `authenticated`. The catalog is cached in Hive. Rows whose `metric` this app version doesn't know are skipped, so new metrics can ship ahead of the app. |

> Only the achievements table has a migration in the repo. The other three were created in the Supabase dashboard; adding migrations for them is on the [roadmap](#14-known-limitations--roadmap).

---

## 6. External APIs

| API | Client | How it's called |
|---|---|---|
| **Gemini** `gemini-flash-latest:generateContent` | `GeminiClient.generateJson` (tips, recovery, exercise guides) and `GeminiClient.generate` (the multi-turn chat) | REST with an `X-goog-api-key` header. Structured calls send `system_instruction` plus `generationConfig.responseMimeType = application/json` and a `responseSchema`. There are up to 3 attempts with linear back-off on **HTTP 503** and a 30 s timeout; any other failure throws `GeminiHttpError`, whose `keyRejected` (HTTP 400/401/403) lets screens say the key needs replacing. "Thought" parts of a reply are skipped. |
| **Open Food Facts** | `add_meal_page.dart` | `cgi/search.pl` for text search and `api/v0/product/{barcode}.json` for scans, with `&lc=<lang>&cc=<country>` taken from the device locale. Nutrients are read per 100 g (`proteins_100g`, `carbohydrates_100g`, `fat_100g`, energy). |
| **wger** `https://wger.de/api/v2` | `ExerciseCacheService` | Paginated (`limit=200`) exercise info with muscles, secondary muscles, equipment and images. The result is cached in the `exercises_cache` box with a **7-day TTL** and a **cache version** (bumped to invalidate). Opening the tab triggers a stale-only refresh. |

---

## 7. Local storage (Hive)

| Box | Owner | Contents |
|---|---|---|
| `daily_workouts` | DailyTrackingService | One entry per day (`yyyy-mm-dd`): `sessions[]` (plan, day, duration, volume, exercises with `reps`, `kg`, `volume`, `e1rm`, `primary`/`secondary` muscles, **`sets[]` of `{reps, kg, rpe?}`**, `completedAt`) plus the day's best `oneRepMaxes`. |
| `daily_calories`, `daily_tracking_meta` | DailyTrackingService | Calories per day; streak and last-open date. |
| `muscle_recovery` | MuscleRecoveryService | Per muscle: `lastTrainedAt`, weighted `lastSessionSets`, `averageRpe`, `recoveryHours`, and the AI's `aiAdjustment` and `aiReason`. Also the daily check-in marker. |
| `body_measurements` | BodyMeasurementService | One session per day: raw readings per site (1–3 each) and optional body-fat %. |
| `weight_history` | WeightLogService | Weigh-ins per user id (`local` when signed out), one per day. |
| `workout_progress` | WorkoutProgressService | In-progress inputs per plan and day, used for autosave and resume. |
| `custom_plans` | LocalPlanService | The user's own plans, plus the Supabase row id once synced. |
| `exercises_cache` | ExerciseCacheService | wger exercises, timestamps, cache version (4: instructions keep their paragraph breaks) and the visible-exercise list. |
| `exercise_guides` | ExerciseGuideService | The user's exercise notes (`note:<key>`) and the guides the coach wrote (`coach:<key>` → `steps`, `avoid`, `savedAt`). Keys come from `ExerciseGuides.storageKeyFor`, so every name of one exercise shares them. |
| `achievements`, `achievement_catalog`, `level_progress`, `xp_claims` | Achievement / ChallengeClaim | Unlocks (id → date), the cached catalog, the last announced level and claimed challenge XP. |
| `chat_sessions` | ChatSessionService | AI chat sessions and their messages. |
| `tip_of_the_day` | TipOfTheDayService | One generated tip per tracking day. |
| `step_counter`, `daily_steps_cache` | StepCounterService | Sensor bookkeeping (see §10.8) and steps per day. |
| `profile_avatar` | AvatarService | Profile photo **bytes** per user (not a file path, so the OS clearing image_picker's cache can't break it). |
| `user_profile_cache`, `app_config` | SupabaseService | The offline profile copy and the device id. |

---

## 8. The workout pipeline

This is the path that turns ticked sets into every number in the app.

```mermaid
sequenceDiagram
    autonumber
    actor U as User
    participant T as StartTrainPage
    participant P as PlayPlanPage
    participant WP as WorkoutProgressService
    participant D as DailyTrackingService
    participant R as MuscleRecoveryService
    participant A as AchievementService
    participant UI as Graphs · Overview · Home

    U->>T: log reps · kg · RPE, tick sets
    T->>T: autosave inputs per exercise
    U->>T: Done on the last exercise
    alt no set ticked at all
        T->>U: "Count all sets as entered?"
    end
    T->>U: summary sheet (time, sets, improvements)
    T-->>P: pop {completed, inputs, duration}
    P->>WP: persist inputs (next session starts from them)
    P->>D: recordWorkout(inputs, planExercises)
    D->>D: per exercise: e1RM, muscles, volume, sets[]<br/>per day: best main-lift 1RMs
    D-->>A: workoutsChanged++
    P->>R: recordWorkout() → per-muscle sets, RPE, recovery hours
    R-->>UI: changes++
    A->>A: evaluate() → unlocks, XP, level
    A-->>UI: unlockedStream / levelUpStream → toast · LevelUpOverlay
```

**Input format.** Each exercise's inputs are a flat `Map<String, String>`: `set{n}_kg`, `set{n}_reps`, `set{n}_rpe` (`0` = not rated) and `set{n}_checked`. Only **ticked** sets count. Data saved before ticking existed is treated as done.

**Muscle resolution.** `ExerciseMuscleResolver` maps wger/free-exercise-db names (English and Latin, such as *latissimus dorsi* → lats) to the app's 17 `MuscleGroup`s. When a plan only says `General`, ordered keyword rules on the exercise name take over: *romanian deadlift* before *deadlift*, *leg curl* before *curl*, *split squat* before *squat*. The resolved primary and secondary muscles are stored with the exercise, so later models never need to guess.

---

## 9. The models

All constants below are defined at the top of their files and are meant to be tuned.

### 9.1 Estimated 1-rep max

`DailyTrackingService._bestOneRepMax`

```text
effective reps  e = reps + min(10 − RPE, 4)      // RIR beyond 4 is a guess
unrated set     RPE = 10                        // conservative
e ≤ 10          Brzycki:   1RM = w · 36 / (37 − e)
e > 10          O'Conner:  1RM = w · (1 + e / 40)   // only if no set has e ≤ 10
```

The best set wins. Each day also keeps the best **main-lift** estimate for `bench`, `squat` and `deadlift`. Exercise names are normalised first: lower-cased, with equipment words like *barbell*, *back*, *flat* and *conventional* dropped and plurals aliased. Variants convert through a ratio; a Romanian deadlift counts as 80% of a deadlift.

### 9.2 Muscle recovery

`MuscleRecoveryService`

```text
base hours        small 48 h (arms, calves, shoulders, traps, core…)
                  medium 60 h (chest, lats, upper back, glutes, adductors)
                  large 72 h (quads, hamstrings, lower back)
volume factor     clamp(0.7 + 0.05 · weightedSets, 0.75, 1.4)   // primary set = 1, secondary = 0.5
intensity factor  clamp(1 + 0.07 · (avgRPE − 8), 0.85, 1.15)
recoveryHours     H = base · volume · intensity                 // time to reach 90 %

base recovery     t < H :  90 · t / H
                  t ≥ H :  90 + 10 · (t − H) / (0.25 · H)        // capped at 100
with AI           final = base + adj · (1 − base / 100),  adj ∈ [−20, +20]
status            < 30 fatigued (red) · < 90 recovering (yellow) · ≥ 90 recovered (green)
```

The AI adjustment fades out as the base approaches 100%, so a pessimistic verdict can *delay* green but never block it.

**AI check-in.** `RecoveryAiService` sends Gemini:

- each trained muscle's base %, sets, RPE and the hours since it was trained;
- the check-in: sleep hours, alcohol, stress 1–5, soreness 1–5 per muscle and notes;
- today's calories;
- the profile.

The response must match a schema `[{muscle, points, reason}]`. Points are clamped to ±20, unknown muscles are dropped, and each adjustment is stored until the muscle is trained again.

### 9.3 Strength balance

`muscle_balance.dart` compares each muscle with **your own median muscle**. Someone who is equally weak everywhere is still *balanced*.

```text
1. best e1RM per exercise over the last 8 weeks
2. index        = e1RM / standard(exercise)          // intermediate standard, × bodyweight
3. muscle index = weighted mean of its exercises     // primary weight 1, secondary 0.5
4. deviation    = index / median(all indices) − 1    // needs ≥ 3 scored muscles
```

- **Standards** are 50 keyword rules (15 dumbbell-specific, 35 general), checked in order with dumbbell values first and specific names before general ones. Examples: bench 1.10× bodyweight, squat 1.45×, deadlift 1.75×, overhead press 0.70×, dumbbell bench 0.38× per dumbbell. Bodyweight itself cancels out, because every index scales with it equally.
- **Sex adjustment.** Scaling everything down for women would also cancel out, so only the *upper/lower* ratio is adjusted (upper ×0.55, lower ×0.70).
- **Not scored:** bodyweight moves and core work. Abs and obliques are shown grey with an explanation.
- **Colour:** within ±10% is solid green. Beyond that the colour fades to blue (lagging) or red (ahead), reaching full colour at ±30%.
- **Score:** each muscle scores 100 inside ±10%, falling linearly to 0 at ±50%. The overall score is the mean, labelled *Great* (≥ 85) · *Good* (≥ 70) · *Some imbalances* (≥ 50) · *Unbalanced*.
- **Tips:**
  - Opposing pairs that are more than 15% apart, such as chest vs back or quads vs hamstrings, each come with exercises to add.
  - After that, the muscles lagging more than 20% are listed.

### 9.4 Training volume (effective sets)

`training_stimulus.dart`

```text
set stimulus      RIR 0–1 → 1.0 · RIR 2 → 0.9 · RIR 3 → 0.7 · RPE ≤ 6 → 0.3
                  unrated → 0.8 · reps < 5 → × 0.6
muscle stimulus   Σ set stimulus · (1 primary | 0.5 secondary)
weekly sets       stimulus over the last 28 days / 4 × responsiveness multiplier
bands             < 10 low · 10–20 adequate · > 20 high
ratio checks      push (chest + shoulders) vs pull (lats + upper back), quads vs hamstrings: > 1.5× apart
```

Low RPEs share a single weight because people misjudge their reps in reserve once it's above about 3, so fine differences there aren't trusted.

**Confidence** is a 0–1 score rated *low* (< 0.4), *medium* or *high* (≥ 0.7):

```text
confidence = 0.5 · min(weeksOfHistory / 12, 1)
           + 0.3 · share of sets with an RPE
           + 0.2 · measurement recency (≤ 14 d: 1 · ≤ 42 d: 0.5 · older: 0.2 · none: 0)
```

### 9.5 Body measurements & calibration

`body_measurement_service.dart` (analysis) and `training_stimulus.dart` (calibration)

- **Protocol:** same time of day, relaxed muscles, tape level and snug, 2–3 readings per site that are averaged. Each of the 14 sites has written instructions.
- **Asymmetry:** for arms, forearms, thighs and calves, flagged only when `|L − R| / mean ≥ 3%` (above tape error) on the **same side in 2 consecutive sessions**. A single occurrence shows as "measure again to confirm".
- **Trends** run from the oldest reading in the last 12 weeks to the latest. If the waist grew at least as fast as the limbs, the gains are flagged as **likely fat**.
- **Proportions:** shoulders:waist, chest:waist, arm:calf and waist:height (profile height converted to cm). Arm:wrist and calf:ankle are added when a frame size has been measured. They're shown with their change and framed against the user's goal, never as "ideal".

**Calibration** learns a per-user, per-muscle *responsiveness* multiplier. It is never a change to the exercise matrix, because a mismatch could come from genetics, food, sleep or fat.

```mermaid
flowchart LR
    A["≥ 8 weeks of<br/>measurements?"] -->|no| X["multiplier = 1.0<br/>(reason shown)"]
    A -->|yes| B["growth per region<br/>avg of first 14 d vs last 14 d"]
    B --> C{"waist grew ≥<br/>mean limb growth?"}
    C -->|yes| X
    C -->|no| D["raw = (g / ḡ) ÷ (s / s̄)<br/>growth vs stimulus, both relative"]
    D --> E["shrink: m = 1 + k·(raw − 1)<br/>k = weeks / (weeks + 24)"]
    E --> F["clamp 0.7 – 1.3"]
```

Regions map to muscles: arm → biceps and triceps, thigh → quads, hamstrings and adductors, and so on. The stimulus is the weekly effective sets over the same measured period.

### 9.6 Graph series

`trend_detail_page.dart` and `progress_stats.dart`

| Series | How it's built |
|---|---|
| **Lift** (bench / squat / deadlift) | The day's best estimated 1RM on each day the lift was trained. |
| **Overall** | The **estimated total**: bench + squat + deadlift. Each lift keeps its last estimate until it's trained again (and uses its first estimate before that), so the total only moves when a lift does instead of zigzagging between push, pull and leg days. It falls back to session volume if no main lift was logged. |
| **Bodyweight** | One weigh-in per day. From 10 weigh-ins on, the line is an **EMA trend** (α = 0.2, seeded with the mean of the first 3) with the raw values drawn as faint dots. The change badge uses the trend. |

The chart is a `CustomPainter`:

- **X axis:** points are spaced by *date*, so gaps stay visible, and hovering snaps to the nearest date.
- **Y axis:** has a minimum span (15% of the value for strength, 3 kg for bodyweight), so one 2.5 kg plate step doesn't fill the whole height.
- **Drawing:** smoothed cubic segments, a gradient fill, a dot per point up to 60 points, and a centred dot for a single point.

The stats page's *Recent progress* rows and the "+x% last month" text come from `liftProgress()` and `strengthChangePercent()` over the last 30 days.

---

## 10. Feature internals

### 10.1 AI coach chat

`ai_chat_page.dart` · `chat_session_service.dart`

```mermaid
flowchart TD
    M["User message"] --> I{"asks for a plan?<br/>generate · create · build · recommend…"}
    I -->|no| G["Gemini: system prompt + profile + history"]
    I -->|yes| Q["Offer: custom plan or<br/>one from the library"]
    Q -->|library| R["rank library plans (Supabase, else built-in)<br/>goal ↔ category +3, minus abs(difficulty − experience)"]
    R --> C["Plan card: next / save / start"]
    Q -->|custom| G
    G --> T{"reply starts with<br/>[WORKOUT_PLAN]?"}
    T -->|no| B["Chat bubble"]
    T -->|yes| P["parse [EX: Name #124; sets #124; reps] lines<br/>→ WorkoutPlan"]
    P --> C
    C -->|save| S["LocalPlanService (Hive) → Supabase<br/>source = ai_generated"]
```

- **Persona:** a casual, motivating gym buddy that only covers training, technique, nutrition, recovery and injury prevention. Anything else gets a friendly redirect.
- **Profile injection:** sex, age, weight, height, goal and training days are appended to the system prompt.
- **Protocol:**
  - Full plans must start with the `[WORKOUT_PLAN]` tag and list each exercise as `[EX: Name | sets | reps]`.
  - A regex turns those lines into a `WorkoutPlan` when the user taps *Save as plan*. Reps can be a range (`8-12`) or a time (`15 mins`) for cardio.
  - The user can also ask the AI to modify a plan that's shown; the current plan is then sent along as extra context.
- **Rendering:** `BotMessageText` shows replies without the raw protocol: `[EX: …]` tags become "• **Name**  3 × 8-12" lines, and markdown headings, bullets, `**bold**` and `*italic*` are drawn as styled text.
- **Library without AI:** *From Library* needs no Gemini call. It ranks the Supabase `workout_plans`, or the built-in `kSuggestedPlans` when that table is empty or unreachable (the same fallback as the Workout tab).
- **Errors:** a rejected API key (HTTP 400/401/403) gets its own message, since waiting won't fix it; other failures say the AI is busy.
- **Experience level** for ranking is derived from training days: ≤ 3 → 1, 4 → 2, 5 → 3, 6+ → 4.
- **Sessions:** several chats are kept in Hive and listed in *Chat history*, so a conversation can be resumed later.

### 10.2 Tip of the day

`TipOfTheDayService`

Once per tracking day, the service sends Gemini:

- the last 7 days of sessions (plan, day, minutes, exercises);
- the best lifts over 90 days;
- each muscle's recovery %;
- the streak, today's calories and weekday;
- the profile.

The answer must be one actionable sentence under 200 characters, with no greeting and no medical claims. It's cached in Hive and deduplicated in flight. When offline, the tip rotates through 7 fallback tips.

### 10.3 Gamification

`Models/achievement.dart` · `AchievementService` · `ChallengeClaimService`

```text
XP     = 50 × workouts + Σ XP of unlocked achievements + claimed challenge XP
level  n → n+1 costs 100·n XP   ⇒  reaching level n takes 50·n·(n − 1) XP  (level 5 = 1,000)
titles < 5 Rookie · < 10 Committed · < 20 Seasoned · < 35 Elite · Legendary Athlete
```

- **Achievements are data, metrics are code.** A row in the `achievements` table names a metric from `kAchievementMetrics`: total workouts, best or current streak, total volume, cardio sessions, early-bird sessions (before 7 AM), claimed XP, total XP, level, lift 1RMs in kg, or lift as a percentage of 1×, 1.5×, 2× or 2.5× bodyweight. It also sets a `target` and an XP reward. Adding an achievement on an existing metric needs **no app release**.
- **Evaluation** runs after every workout or claim, in a loop: unlocking an achievement adds XP, which can unlock XP-based achievements in turn. Unlocks are stored by id with a date. Ids are never renamed; retired achievements are set to `active = false`, and users who earned them keep them.
- **Level-ups** are detected by comparing against the last announced level. The first evaluation at startup is silent.
- **Challenges** on the athlete page are either one-time or repeatable (once per tracking day), and their XP feeds the same total.

### 10.4 Nutrition

- **Search:** Open Food Facts text search with *best match / more results* sections, a verified-only filter, plus **barcode** (`mobile_scanner`) and **voice** (`speech_to_text`) input.
  - Open Food Facts matches loosely and orders by popularity, so `rankByName` (`data/food_search_ranking.dart`) re-ranks each page by name: +3 per query word found as a whole word (plurals included), +1 when a word only starts with it, +0.5 when the name starts with the query; ties keep the server order. "chicken" therefore ranks chicken products above chickpeas.
  - Requests ask only for the fields the list needs (`fields=`), 25 per page; *Show more results* appends the next page. A failed request shows a retry message rather than "No results".
- **Meals** are grouped by slot, with calories and macros per item; daily calories are stored per tracking day.
- **Daily targets** (`data/nutrition_targets.dart`) follow the profile: protein 2.0 g/kg (2.2 when losing fat or recomposing), fat 0.9 g/kg (0.8 when losing fat), and carbs 3 / 4 / 5 g/kg for ≤ 3, 4–5 and 6+ training days (+0.5 when building muscle, −1 when losing fat), rounded to 5 g. Fixed defaults are shown until the profile has a bodyweight.
- **Workout meals:** *Add To Meal Plan* logs that meal's calories for today; *Explore Plans* scrolls to the meal cards.
- **Water tracker:** quick-add sizes from 150 ml to 1 L, or a custom amount, towards a 3 L goal.

### 10.5 Plans & scheduling

- **Sources:**
  - the built-in `kSuggestedPlans` (9 programmes);
  - Supabase `workout_plans`;
  - the user's own `custom_plans` in Hive, synced to `user_saved_plans`;
  - AI-generated plans.
- **Share codes:** `base64url(utf8(json(plan)))` with the padding stripped, so they're easy to paste. Decoding restores the padding before parsing.
- **Weekly schedule** (`weekly_schedule.dart`): maps each plan's chosen weekdays to its days and merges them with the workout history. That's how the home week strip shows "trained" dots and today's session.
- **Autosave:** inputs are persisted per plan and day, so leaving mid-workout keeps your progress without recording a workout.
- **Covers** (`PlanCover`): the user's photo, the bundled image, or a drawn gradient cover when a plan has no picture or its image fails to load. The built-in covers in `assets/img/plans/` are the app's own neon artwork (one per programme, plus spares for calisthenics). Plans saved before the artwork changed still name the old files; `planCoverAsset` maps those paths to the new covers, preferring the built-in plan with the same title.
- **Offline:** the Workout tab loads the Supabase library separately from the saved plans. If the cloud is unreachable, the built-in library and the user's plans still show.

### 10.6 Exercise library

`ExerciseCacheService` · `exercise_visibility_page.dart`

The wger exercises are cached for 7 days. A PIN-protected admin screen chooses which exercises appear in the plan builder, and the builder filters by body part and equipment.

**Exercise pictures** (`ExerciseMuscleMap` in `SharedWidgets/exercise_muscle_map.dart`). Only about a third of wger's exercises have a photo, and the built-in plans name their exercises without one, so every exercise is drawn as a muscle map instead:

- `ExerciseMuscleResolver` gives the primary and secondary muscles (from the library data, or from the name). The anatomy SVGs are recoloured with the same code as the Fitness Overview (`SharedWidgets/anatomy_svg.dart`): primary muscles in the accent colour, secondary ones dimmer, the rest dark.
- Wide boxes show front and back. Squarish ones show the side with more primary muscles and zoom into the upper or lower half of the body, so the muscles stay readable at 44–60 px.
- Exercises with no muscles (runs, walks, warm-ups) get a cardio or dumbbell card.
- Coloured SVGs are cached per muscle combination and theme, so a long list only builds a handful.
- The exercise details pop-up and the exercise info sheet show the wger photo as a form reference when there is one, with its CC BY-SA credit, and fall back to the muscle map (`ExercisePicture`). Plan exercises now save the photo's full address; older saves kept only the file name, which can't be resolved.

**Form guides and notes** (`exercise_guides.dart`, `exercise_guide_data.dart`, `ExerciseGuideService`, `SharedWidgets/exercise_info_sheet.dart`). Tapping an exercise in the plan overview or on the live-training card opens `ExerciseInfoSheet`: picture, sets, main muscles, how to do it and the user's note. The day editor's details pop-up embeds the same `ExerciseGuideSection`.

```mermaid
flowchart LR
    N["exercise map<br/>name · instructions · notes"] --> B{"hand-written guide?<br/>name, alias or plan-step pattern"}
    B -->|yes| G["numbered steps + Watch out for"]
    B -->|no| O{"text saved with it?<br/>instructions · description · notes"}
    O -->|yes| L["wger / plan text"]
    O -->|no| C{"coach guide saved<br/>on the device?"}
    C -->|yes| G
    C -->|no| W{"wger library match<br/>by name?"}
    W -->|yes| L
    W -->|no| A["Ask the coach button"]
    A -->|Gemini JSON| G
```

- **Hand-written guides:** 107 entries in `kGuideEntries` cover every exercise in `kSuggestedPlans` plus the names the AI coach uses most. Each has 3–5 steps (setup first) and 1–3 common mistakes. `kPatternGuides` covers plan steps written as sentences: warm-up, cool-down, run/walk intervals, continuous runs, zone 2, light cardio and "× 3 rounds". Exact names are checked before the patterns, so "Walking Lunges" gets the lunge guide, not a walking one.
- **Names:** `splitExerciseName` separates the prescription the built-in plans write into the name ("Bench Press 4×5", "Jump Squats 40 s / 20 s rest"). The plan overview shows the clean name with the prescription underneath. `exerciseGuideKey` lower-cases the name and drops the prescription, brackets, sides and plurals. It also spells out DB/BB/KB and joins spellings like push-ups/pushups, so "Incline DB Press 3×8" and "Incline Dumbbell Presses" share a key.
- **Library match:** library exercises carry wger's description in `instructions`. `ExerciseCacheService.stripHtml` keeps paragraphs and list items as separate lines; cache version 4 refetches once to pick that up. Other names are matched against the cached library: an exact key first, then the closest name containing all of the name's words with at most two extra words, longest text on a tie. One-word names only match exactly. The sheet names the library exercise when the match wasn't exact.
- **Coach:** `askCoach` sends the clean name through `GeminiClient.generateJson` with a schema of `known`, `steps[]` and `avoid[]`. It keeps at most 6 steps and 4 mistakes and needs at least 2 steps. It saves the result in the `exercise_guides` box, so each exercise is asked about once; simultaneous taps share one request. Errors are shown in place: unknown exercise, rejected key, missing key, busy model or offline.
- **Notes:** up to 300 characters per exercise, stored under the same key, so a note follows the exercise into every plan and between its names (aliases of a hand-written guide share it). The live-training card shows the note in a pill, or "Form guide" when there's none. The plan overview shows it under the exercise.
- **Credits:** wger text is credited "From the wger exercise library (CC BY-SA)". Coach text says it was written by Corely AI. Hand-written guides need no credit.
- Reads tolerate the box not being open (screens rendered without the full startup simply show no notes); writes require `ExerciseGuideService.init()`.

### 10.7 Weight log

`WeightLogService` · `log_weight_sheet.dart`

- **One entry per day:** logging a day again replaces that entry. It's stored at noon so time zones never shift the day.
- **Accounts:** entries are keyed by the signed-in user id, or `local` when signed out, so the graph works offline.
- **Units:** values are converted between kg and lbs to match the profile.
- **Backfill:** the sheet logs *today*, *yesterday* or any day up to a year back, and shows when it would replace an existing entry.

### 10.8 Steps, streaks and the app clock

- **Steps** (`StepCounterService`): the pedometer reports *steps since boot*. The service stores a per-day baseline, carries the count across a reboot (when the sensor value drops) and across midnight, and handles permission refusal and devices without a sensor.
- **Streak:** consecutive local calendar days on which the app was opened, refreshed on startup and when the app resumes.
- **App clock:** every service reads `DailyTrackingService.trackingDate` (and recovery reads `MuscleRecoveryService.currentTime`), both built on a swappable `DailyTrackingService.clock`, so tests can move to later days without waiting.

---

## 11. Testing

```bash
cd main_build
flutter analyze
flutter test
```

There are **165 tests** across 23 files, and all of them pass.

| Area | Files |
|---|---|
| Tracking, 1RM, streaks, set storage | `daily_tracking_service_test.dart` |
| Recovery model, SVG id mapping, AI adjustments | `muscle_recovery_test.dart`, `recovery_check_in_page_test.dart` |
| Strength balance | `muscle_balance_test.dart` |
| Effective sets, confidence, calibration | `training_stimulus_test.dart` |
| Measurements: asymmetry, trends, proportions, storage | `body_measurement_test.dart` |
| Weight log, sample-data cleanup, achievement revocation, graph page, log-weight sheet | `weight_log_test.dart` |
| Achievements, levels, challenges, level-up overlay | `achievement_test.dart`, `challenge_claim_test.dart`, `level_up_overlay_test.dart` |
| Workout flow: autosave, finish, unticked-sets prompt | `workout_autosave_test.dart` |
| Stats page and Fitness Overview widgets | `fitness_overview_test.dart` |
| Steps, schedule, tip of the day | `step_counter_test.dart`, `weekly_schedule_test.dart`, `tip_of_the_day_service_test.dart` |
| AI chat: library without AI, reply formatting | `ai_chat_page_test.dart` |
| Food search ranking | `food_search_ranking_test.dart` |
| Nutrition targets, logging a suggested meal | `nutrition_test.dart` |
| Plan covers, old image paths, offline Workout tab | `plan_covers_test.dart` |
| Exercise muscle maps, exercise photo addresses | `exercise_muscle_map_test.dart` |
| Form guides: built-in plan coverage, guide shape, alias clashes, name matching, plan steps | `exercise_guides_test.dart` |
| Guide choice, library match by name, coach (one request, saved, failures), notes, wger HTML | `exercise_guide_service_test.dart` |
| Exercise info sheet, Ask the coach, adding and deleting a note | `exercise_info_sheet_test.dart` |

**Techniques**

- Every Hive test opens a fresh temporary directory.
- AI services expose a swappable `callModel` (`@visibleForTesting`), so prompts and parsing are tested without the network.
- Widget tests that write to Hive alternate `runAsync` and `pump` until the background writes land.
- The app clock (`DailyTrackingService.clock`) is swappable, so day-based features such as daily challenges and the tip of the day are tested by moving to the next day.

---

## 12. Security & privacy

| Topic | Status / recommendation |
|---|---|
| **`.env` in the app bundle** | `.env` is git-ignored, but it's also listed under `assets:` in `pubspec.yaml` and loaded at runtime, so its values ship **inside the app binary**. The Supabase **anon key** is designed to be public (it's protected by RLS). The **Gemini key is not**: before a public release, move the Gemini calls behind a server-side proxy such as a Supabase Edge Function. |
| **Row-level security** | `achievements` is read-only for clients. Make sure `user_profiles` allows each user only their own row (`auth.uid() = user_id`). `user_saved_plans` is keyed by device id; tie it to `auth.uid()` before relying on it for multi-device sync. |
| **On-device data** | Training data, measurements, weigh-ins and photos stay in local Hive boxes, which are unencrypted. Consider `HiveAesCipher` with a key in secure storage if the threat model needs it. |
| **AI data minimisation** | Prompts include only what each feature needs: profile basics, recent sessions, recovery and calories. No names or emails are sent to Gemini. |

---

## 13. Extending the app

- **Add an achievement:** insert a row into `achievements` with an existing `metric`, a `target` and an `xp` value. It appears on the next launch with no release needed.
- **Add a metric:** add an entry to `kAchievementMetrics` (and to the default list if it should work offline). Older app versions skip rows with metrics they don't know.
- **Tune a model:** each model file starts with its constants, such as `kTargetLow`/`kTargetHigh`, `_rirWeight`, `kBalancedBand`, the strength standards, and `kAsymmetryThreshold` and `kShrinkageWeeks`. The unit tests pin the behaviour.
- **Add a muscle region:** add a `MuscleGroup` with its SVG element ids. The silhouette test checks that every id exists in both the front and back SVGs.
- **Add a curated plan:** add an entry to `kSuggestedPlans` and run `SupabaseService.seedSuggestedPlansToDb()`, or insert a row into `workout_plans`.
- **Add a form guide:** add a `GuideEntry` to `kGuideEntries` with the exercise's name, its other names, 3–5 steps and 1–3 mistakes. The tests check the shape, that no name points at two guides, and that every exercise in `kSuggestedPlans` has a guide, so a new built-in plan fails the tests until its exercises are covered.

---

## 14. Known limitations & roadmap

- Migrations for `user_profiles`, `workout_plans` and `user_saved_plans`, with RLS policies.
- A server-side Gemini proxy (see §12), and per-user AI usage limits on chat sessions.
- Workouts, weigh-ins and measurements are device-local; **cloud backup and multi-device sync** is the next big step.
- Strength standards, set-stimulus weights and volume bands are evidence-informed starting values that still need validation against coach-labelled programmes.
- Using **strength progression** as a second calibration signal alongside tape measurements.
- Illustrations for each measurement site; imperial measurement input.
- A full-app smoke test that boots `CorelyApp` with Supabase stubbed out.

<div align="center">
<br>
<img src="images/mascot.png" width="220" alt="Athrion coach">
<br>
<sub><a href="../README.md">← Back to the README</a></sub>
</div>
