<div align="center">

<img src="docs/images/logo.png" alt="Athrion logo" width="300">

# Athrion — AI Coach

**Train · Fuel · Track · Achieve · Level up**

*Your AI coach. Your progress. Unlimited.*

[![Flutter](https://img.shields.io/badge/Flutter-3.41-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.9-0175C2?logo=dart&logoColor=white)](https://dart.dev)
[![Supabase](https://img.shields.io/badge/Backend-Supabase-3ECF8E?logo=supabase&logoColor=white)](https://supabase.com)
[![Gemini](https://img.shields.io/badge/AI-Google%20Gemini-8E75B2?logo=googlegemini&logoColor=white)](https://ai.google.dev)
![Platforms](https://img.shields.io/badge/platforms-Android%20·%20iOS%20·%20Windows%20·%20macOS%20·%20Linux-555)

</div>

---

Athrion is a cross-platform fitness app that works like a coach in your pocket. It plans your training, logs every set, and shows you how your body is actually responding. It knows which muscles are still recovering, which are lagging behind, and whether you're doing enough volume. Then it turns all of that into progress you can see and XP you can earn.

Most fitness apps stop at "you lifted 80 kg today". Athrion goes further:

- **It reasons about your body, not just your logs.** A per-muscle recovery model, a strength-balance analysis and an effective-sets volume model run on every workout you finish.
- **It talks back.** A built-in AI coach writes training plans that you can save and start with one tap. It also gives you a personalised tip every day and adjusts your recovery estimate based on how you slept and how sore you are.
- **It keeps you coming back.** Streaks, XP, levels, achievements and a full-screen level-up celebration.
- **It's offline-first.** Your training data lives on your device and the app works without a connection. The cloud handles accounts, your profile and the shared catalogs.

<div align="center">
<img src="docs/images/home-week.png" width="240" alt="Home: tip of the day and this week's plan">
<img src="docs/images/balance-view.png" width="190" alt="Muscle balance map">
<img src="docs/images/strength-overall-1y.png" width="215" alt="One year of strength progress">
<img src="docs/images/recovery-map.png" width="230" alt="Muscle recovery map">
</div>

> **The codebase is named `Corely`.** Athrion is the product name; the Flutter project, its classes (`CorelyApp`, `CorelyColors`) and the repository still use the original name.

**Contents:** [Meet the coach](#-meet-the-coach) · [Features](#-features) · [How it works](#-how-it-works) · [Tech stack](#-tech-stack) · [Getting started](#-getting-started) · [Project structure](#-project-structure) · [Technical deep dive →](docs/TECHNICAL.md)

---

## 🤖 Meet the coach

<img src="docs/images/mascot.png" align="right" width="300" alt="The Athrion AI coach mascot">

The Athrion coach is a friendly robot. It greets you in the AI chat, cheers you on in the food search and sits behind every AI feature in the app.

It's powered by **Google Gemini** and does four jobs:

1. **Chats** about training, technique, nutrition and recovery, and politely refuses anything off-topic.
2. **Writes complete workout plans** tailored to your goal, age, bodyweight and training days. Each plan appears as a card you can save and start straight away.
3. **Recommends** a plan from the curated library, ranked against your goal and experience.
4. **Adjusts your recovery** after a daily check-in about sleep, alcohol, stress and soreness, and writes a fresh **tip of the day** from your own data.

The AI is always *advisory and bounded*. Recovery, balance and volume are computed by deterministic models; the AI can nudge recovery by at most ±20 points and never overrides the maths.

<br clear="right">

---

## ✨ Features

### 🏋️ Train

| | |
|---|---|
| **Programme library** | Nine built-in programmes (Push/Pull/Legs, 5×5 Stronglifts, Starting Strength, Upper/Lower, PHAT, Arnold Split, Couch to 5K, HIIT, Zone 2) plus a cloud library served from Supabase, grouped by category with difficulty ratings. Your own plans live in a separate **Custom** tab. |
| **Plan builder & editor** | Create plans from scratch or edit any plan: days, exercises, sets, reps and training weekdays. A day picker suggests well-spread training days. |
| **Share codes** | Every plan can be exported as a compact share code (base64url JSON) and imported on another device. |
| **Live training mode** | Step through each exercise logging reps, weight and **RPE** per set, tick sets as done, add sets, and see a summary with what you improved. Progress autosaves, so you can leave mid-session and resume later. |
| **RPE guide** | A built-in explainer (tap the ⓘ next to RPE) keeps effort ratings consistent, because bad RPE input is the biggest source of noise. |
| **Exercise library** | Hundreds of exercises from the open [wger](https://wger.de) database with primary and secondary muscles, equipment and images. Filter by body part and equipment; the library is cached on-device for a week. |
| **Supplements guide** | Info cards for whey, casein, creatine, BCAAs, pre-workout, omega-3, multivitamins and caffeine. |

<div align="center">
<img src="docs/images/rpe-sheet.png" width="230" alt="RPE guide">
</div>

### 📈 Track your progress

- **Home dashboard:** greeting, current streak, today's focus, a **daily steps ring** (device pedometer), the AI **tip of the day** and a **this-week strip** that marks what you trained and what's planned.
- **Strength graph:** estimated 1-rep max for bench, squat and deadlift, or your **estimated total** of all three, over 1 month, 3 months, 6 months or a year. Points are spaced by date, and you can scrub to inspect any day.
- **Bodyweight graph:** raw weigh-ins as dots under a **smoothed trend line**, so water swings don't hide the real direction. A **Log weight** button records today, yesterday or any earlier day.
- **Recent progress:** how much each main lift's 1RM moved in the last 30 days.

<div align="center">
<img src="docs/images/strength-bench-3m.png" width="215" alt="Bench press estimated 1RM, 3 months">
<img src="docs/images/strength-deadlift.png" width="205" alt="Deadlift estimated 1RM, 6 months">
<img src="docs/images/bodyweight-1y.png" width="215" alt="Bodyweight with trend line, 1 year">
<img src="docs/images/log-weight-sheet.png" width="215" alt="Log weight for today or an earlier day">
</div>

### 🫀 Fitness Overview: your body at a glance

An anatomical front/back silhouette in which every muscle is coloured by one of three models.

**1. Recovery.** Each muscle tracks its last session's volume and intensity. It goes from red (fatigued) through yellow (recovering) to green (recovered) as the hours pass. A **daily check-in** lets the AI fine-tune the estimate.

<div align="center">
<img src="docs/images/recovery-map.png" width="230" alt="Recovery map">
<img src="docs/images/recovery-details.png" width="260" alt="Per-muscle recovery percentages">
</div>

**2. Strength balance.** Each muscle's strength is compared with *your own* average rather than with other people. Blue means lagging, green means balanced, red means ahead. You get a **balance score** and concrete tips such as *"Your chest is 30% ahead of your back. Add more rows."*

<div align="center">
<img src="docs/images/balance-top.png" width="215" alt="Strength balance silhouette">
<img src="docs/images/balance-breakdown.png" width="215" alt="Balance score, tips and muscle breakdown">
<img src="docs/images/balance-score.png" width="215" alt="Balance score card from a real session">
</div>

**3. Training volume.** Effective sets per muscle per week, where harder sets count more. Each muscle is rated *low*, *adequate* or *high*, with push/pull and quad/hamstring ratio checks and a **confidence indicator** showing how much data the verdict rests on.

<div align="center">
<img src="docs/images/volume-view.png" width="215" alt="Training volume silhouette">
<img src="docs/images/volume-sets.png" width="215" alt="Weekly effective sets with confidence">
</div>

**Body measurements.** Log tape measurements (2–3 readings per site, averaged) with a standardised protocol. Athrion uses them three ways:

- It flags **left/right asymmetries** that persist across sessions.
- It shows **trends and proportions** (shoulders:waist, waist:height and more), with a warning when the waist grows as fast as the limbs.
- After 8+ weeks it **calibrates the volume model** to how your muscles actually respond.

<div align="center">
<img src="docs/images/measurement-input.png" width="215" alt="Measurement input with protocol">
<img src="docs/images/measurements-card.png" width="215" alt="Asymmetry, changes and proportions">
</div>

### 🥗 Fuel

- **Food search** across the open [Open Food Facts](https://world.openfoodfacts.org) database, localised to your language and country.
- **Barcode scanner** (camera) and **voice search** (speech-to-text).
- Meals by slot (breakfast, lunch, dinner, snacks, smoothies), calories and macros per meal, and a daily calorie log.
- **Water tracker** with quick-add sizes towards a 3 L daily goal.

<div align="center">
<img src="docs/images/food-search.png" width="230" alt="Food search with the coach mascot">
<img src="docs/images/food-results.png" width="240" alt="Food search results">
</div>

### 🏆 Achieve & level up

- **XP** for every finished workout, every unlocked achievement and every claimed challenge.
- **Levels** with titles (*Rookie → Committed → Seasoned → Elite → Legendary Athlete*). Each level costs a little more than the last.
- **Achievements** served from the cloud (First Step, Consistency, Iron Will, Strength Legend…). New ones can be added without an app update.
- **Athlete profile** with claimable daily and one-time challenges.
- A full-screen **level-up celebration** and unlock toasts wherever you are in the app.

<div align="center">
<img src="docs/images/level-up.png" width="300" alt="Level-up celebration">
<img src="docs/images/achievements.png" width="250" alt="Achievements">
<img src="docs/images/athlete-profile.png" width="215" alt="Athlete profile with challenges">
</div>

### 👤 Account & personalisation

- Sign up with email/password or **Google**, with password reset by email.
- **Onboarding:** goal (muscle, fat loss, recomposition, strength), sex, date of birth, height and weight with units, and training days per week.
- Profile photo, light and dark themes, plus account, notification and privacy settings.

---

## 🧠 How it works

```mermaid
flowchart LR
    subgraph Device["📱 On the device"]
        UI["Flutter UI<br/>Home · Workout · Stats · Nutrition"]
        Models["Deterministic models<br/>1RM · recovery · balance · volume · calibration"]
        Hive[("Hive<br/>local database")]
        Sensors["Pedometer · camera · microphone"]
    end
    subgraph Cloud["☁️ Cloud"]
        Auth["Supabase Auth"]
        PG[("Supabase Postgres<br/>profiles · plans · achievements")]
        Gemini["Google Gemini<br/>chat · tips · recovery"]
        OFF["Open Food Facts"]
        Wger["wger exercise DB"]
    end
    UI <--> Models
    Models <--> Hive
    Sensors --> UI
    UI <--> Auth
    UI <--> PG
    UI --> Gemini
    UI --> OFF
    UI --> Wger
```

1. **Your training data is yours.** Workouts, sets, weigh-ins, measurements and recovery live in an on-device Hive database. Every graph and model reads from it instantly, even offline.
2. **The cloud handles identity and shared content.** Supabase provides authentication, your profile, the curated plan library and the achievement catalog.
3. **The models are maths, not magic.** Estimated 1RMs (Brzycki/O'Conner with RPE), time-based recovery curves, median-relative strength balance and RPE-weighted effective sets are deterministic and unit-tested.
4. **The AI adds context.** Gemini writes plans and tips and nudges recovery within strict bounds using structured JSON output.

The full architecture, every algorithm with its formulas, the database schema and the data flows are in the **[technical deep dive](docs/TECHNICAL.md)**.

---

## 🧰 Tech stack

| Area | Technology |
|---|---|
| App framework | Flutter 3.41 · Dart 3.9 (Android, iOS, Windows, macOS, Linux) |
| Local storage | Hive (`hive`, `hive_flutter`) |
| Backend | Supabase: Auth (email, Google OAuth), Postgres, row-level security |
| AI | Google Gemini (`gemini-flash-latest`) over REST, with structured JSON output |
| Nutrition data | Open Food Facts API |
| Exercise data | wger REST API |
| Device features | `pedometer`, `permission_handler`, `mobile_scanner`, `speech_to_text`, `image_picker` |
| Rendering | `flutter_svg` + `xml` (live-coloured anatomy SVGs), custom `CustomPainter` charts |
| Tests | `flutter_test`: 115 unit and widget tests |

---

## 🚀 Getting started

### Prerequisites

- Flutter **3.41+** (Dart **3.9+**): `flutter doctor` should be green for your target platform
- A [Supabase](https://supabase.com) project (free tier is fine)
- A [Gemini API key](https://aistudio.google.com/apikey)

### 1. Clone and install

```bash
git clone https://github.com/AchrefBacklouti/Corely_App.git
cd Corely_App/main_build
flutter pub get
```

### 2. Configure

```bash
cp .env.example .env
```

```ini
SUPABASE_URL=https://<your-project>.supabase.co
SUPABASE_ANON_KEY=<your anon key>
GEMINI_API_KEY=<your Gemini key>
```

`.env` is git-ignored. See [Security notes](docs/TECHNICAL.md#13-security--privacy) before shipping a build.

### 3. Set up the database

Run [`supabase/migrations/20261028000000_achievements.sql`](main_build/supabase/migrations/20261028000000_achievements.sql) in the Supabase SQL editor (or `supabase db push`). Create the `user_profiles`, `workout_plans` and `user_saved_plans` tables as described in the [schema section](docs/TECHNICAL.md#5-backend-supabase). For Google sign-in, enable the Google provider in Supabase Auth.

### 4. Run

```bash
flutter run            # pick a device
flutter run -d windows # or a specific one
```

### 5. Test

```bash
flutter analyze
flutter test
```

> **Sample data mode.** While the analytics features are being built, the app seeds a realistic year of training, weigh-ins and measurements so every graph and view has something to show. The first launch in this mode also deletes data that was entered by hand earlier, once only. Set `kUseMockData = false` in [`lib/data/mock_data_service.dart`](main_build/lib/data/mock_data_service.dart) to turn it off; all sample data is removed on the next launch. [Details](docs/TECHNICAL.md#11-sample-data-mode).

---

## 🗂️ Project structure

```text
Corely_App/
├── README.md                 ← you are here
├── docs/
│   ├── TECHNICAL.md          ← architecture, algorithms, backend
│   └── images/               ← screenshots and brand art
└── main_build/               ← the Flutter project
    ├── lib/
    │   ├── main.dart         ← startup: env, Hive, Supabase, services
    │   ├── config/           ← .env loader
    │   ├── Controllers/      ← UserProvider (profile state)
    │   ├── Models/           ← muscle groups, achievements, profile, food…
    │   ├── data/             ← services & models: tracking, recovery,
    │   │                       balance, volume, measurements, AI, Supabase…
    │   ├── Theme/            ← light/dark theme, CorelyColors
    │   └── Views/            ← auth, onboarding, home, workout, stats,
    │                           nutrition, settings, AI chat
    ├── assets/               ← fonts, icons, anatomy SVGs, plan images
    ├── supabase/migrations/  ← SQL migrations
    └── test/                 ← unit & widget tests
```

---

## 🙏 Credits

- Exercise data from **[wger](https://wger.de)** (CC-BY-SA).
- Food data from **[Open Food Facts](https://world.openfoodfacts.org)** (Open Database License).
- AI by **Google Gemini**. Backend by **Supabase**.

<div align="center">
<sub>Built with Flutter · Athrion: your AI coach, your progress, unlimited.</sub>
</div>
