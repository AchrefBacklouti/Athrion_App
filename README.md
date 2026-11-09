<div align="center">

<img src="docs/images/athrion-logo.png" alt="Athrion: Train · Fuel · Track · Achieve · Level up. Your AI coach. Your progress. Unlimited." width="720">

# Athrion — AI Coach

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

> **The codebase is named `Corely`.** Athrion is the product name; the Flutter project, its classes (`CorelyApp`, `CorelyColors`), the chat persona (*Corely AI*) and the repository still use the original name.

**Contents:** [Meet the coach](#-meet-the-coach) · [A tour of the app](#-a-tour-of-the-app): [Home](#-1-home-your-day-at-a-glance) · [Workout](#%EF%B8%8F-2-workout-plans-and-live-training) · [Analytics](#-3-analytics-see-what-your-training-is-doing) · [Nutrition](#-4-nutrition-fuel-your-training) · [Achieve & level up](#-achieve--level-up) · [How it works](#-how-it-works) · [Tech stack](#-tech-stack) · [Getting started](#-getting-started) · [Project structure](#%EF%B8%8F-project-structure) · [Technical deep dive →](docs/TECHNICAL.md)

---

## 🤖 Meet the coach

<img src="docs/images/mascot.png" align="right" width="300" alt="The Athrion AI coach mascot">

The Athrion coach is a friendly robot. It floats as a bubble over every main page (drag it wherever it's out of your way), greets you in the AI chat, cheers you on in the food search and sits behind every AI feature in the app.

It's powered by **Google Gemini** and does five jobs:

1. **Chats** about training, technique, nutrition and recovery, and politely refuses anything off-topic.
2. **Writes complete workout plans** tailored to your goal, age, bodyweight and training days. You can save a plan and start it straight away.
3. **Recommends** a plan from the curated library, ranked against your goal and experience, and rewrites it on request.
4. **Adjusts your recovery** after a daily check-in about sleep, alcohol, stress and soreness, and writes a fresh **tip of the day** from your own data.
5. **Explains any exercise** the app has no guide for yet: one tap writes a short how-to that stays on your phone.

The AI is always *advisory and bounded*. Recovery, balance and volume are computed by deterministic models; the AI can nudge recovery by at most ±20 points and never overrides the maths.

<br clear="right">

---

## ✨ A tour of the app

Athrion has four main pages, one per tab in the bottom bar: **Home**, **Workout**, **Analytics** and **Nutrition**. Here's what each one shows, how you'd use it, and what you get out of it.

### 🏠 1. Home: your day at a glance

<div align="center">
<img src="docs/images/main_page_upper_half.png" width="240" alt="Home page: greeting, streak, focus, daily steps and achievements">
<img src="docs/images/main_page_bottom_half.png" width="240" alt="Home page, scrolled: level, tip of the day and this week's plan">
</div>

Open the app and Home answers *"what do I do today, and how am I doing?"* in a few seconds:

- **Greeting, streak and focus.** Your **current streak** counts the days in a row you've opened the app, and **Focus** repeats the goals you picked at sign-up (here *Build strength, Build more muscle*), so every session has a purpose.
- **Daily steps.** A ring fills up from your phone's pedometer through the day. On devices without a step sensor it simply says so.
- **Achievements.** Your **level** and title, the XP bar to the next level, your latest badges and the **next achievement** within reach, with its progress (*Strength Legend · 87%: deadlift twice your bodyweight*). Tap it to see them all.
- **Tip of the day.** One short, practical tip the AI coach writes from your own recent training, recovery and calories.
- **This week.** Your active plan's week at a glance: ticks on the days you trained, dots on the days still planned, today highlighted. Underneath is **today's session** with every exercise and its sets × reps (*Day 6 – Legs B: Front Squat 4×5, Hack Squat 3×10…*), so you walk into the gym knowing exactly what to do.

### 🏋️ 2. Workout: plans and live training

<div align="center">
<img src="docs/images/Workout_page_suggested_view.png" width="240" alt="Workout page: suggested programmes by category">
<img src="docs/images/Workout_page_custom_workouts_view.png" width="240" alt="Workout page: your custom plans">
<img src="docs/images/Workout_page_play_edit_share_delete_choice_view.png" width="240" alt="Plan actions: play, edit, share, delete">
</div>

The Workout page is where you choose *what* to train and then *do* it.

1. **Find a plan.** The **Suggested** tab lists curated programmes by category (Cardio, Strength, Hypertrophy…) with duration and difficulty. Tap **Add**, pick the weekdays you'll train, and the plan shows up on Home's week strip.
2. **Make it yours.** The **Custom** tab holds your own plans. **Add another plan** opens the plan builder.
3. **Train.** Tap a plan to **Play** it, **Edit** it, **Share** it as a code, or **Delete** it.

| | |
|---|---|
| **Programme library** | Nine built-in programmes (Push/Pull/Legs, 5×5 Stronglifts, Starting Strength, Upper/Lower, PHAT, Arnold Split, Couch to 5K, HIIT, Zone 2) plus a cloud library served from Supabase, grouped by category with difficulty ratings. Switch between a grid and a list, and search within a category. |
| **Plan builder & editor** | Create plans from scratch or edit any plan: days, exercises, sets, reps and training weekdays. A day picker suggests well-spread training days. |
| **Share codes** | Every plan can be exported as a compact share code and imported on another device, so you can pass your programme to a training partner. |
| **Live training mode** | Step through each exercise logging reps, weight and **RPE** per set, tick sets as done, add sets, and see a summary with what you improved. Progress autosaves, so you can leave mid-session and resume later. Every finished workout feeds the graphs, the body models and your XP. |
| **RPE guide** | A built-in explainer (tap the ⓘ next to RPE) keeps effort ratings consistent, because bad RPE input is the biggest source of noise. |
| **Exercise library** | Hundreds of exercises from the open [wger](https://wger.de) database with primary and secondary muscles, equipment and photos. Filter by body part and equipment; the library is cached on-device for a week. |
| **Muscle maps** | Every exercise is pictured as a small body map with the muscles it trains lit up: main muscles bright, helpers dimmer. It works for every exercise, offline, and tells you at a glance what a movement hits. An exercise's info sheet adds its photo as a form reference, when one exists. |
| **Form guides** | Tap any exercise (in the plan overview, during training or in the plan builder) to see how to do it: numbered steps and the usual mistakes to watch out for. Every exercise in the built-in programmes has a hand-written guide, as do the ones the coach suggests most. Library exercises fall back to wger's own description, and for anything else **Ask the coach** writes a guide in a few seconds and keeps it on your phone. |
| **Exercise notes** | Write your own cues for any exercise, like seat height, grip or "pause on the chest". A note follows the exercise into every plan and shows on the exercise card while you train. |
| **Supplements guide** | Info cards for whey, casein, creatine, BCAAs, pre-workout, omega-3, multivitamins and caffeine. |

#### Let the coach build it for you

Don't want to pick a plan yourself? Tap the robot bubble and ask.

<div align="center">
<img src="docs/images/AI_chat_prompt_generate_workout.png" width="240" alt="Asking the AI coach for a workout: from the library or generated">
<img src="docs/images/AI_Chat_add_plan_view.png" width="240" alt="A recommended plan card and the training-day picker">
<img src="docs/images/Ai_chat_preview_workout.png" width="240" alt="Previewing a recommended plan's days and exercises">
</div>

1. **Ask** in plain words, for example *"generate a workout for me for bigger shoulders"*. The coach offers two routes: a plan **From Library**, or a fully custom one it will **Generate**.
2. **From Library** picks the curated programme that best fits your profile and shows it as a card with four actions: **Preview**, **Add Plan**, **Modify** and **Another** (next suggestion).
3. **Preview** shows the plan with its description and difficulty; tap a session to see its exercises, sets and reps. **Add Plan** asks *"When will you train?"*, maps each session to the days you pick and saves the plan to your Workout tab.

<div align="center">
<img src="docs/images/AI_chat_modify_plan_request.png" width="240" alt="Asking the coach to modify a recommended plan">
<img src="docs/images/AI_chat_modify_plan_answer.png" width="240" alt="The coach's modified plan with a Save as plan button">
</div>

4. **Modify** lets you change anything in plain language (*"make it 4 days"*, *"add some cardio"*, *"swap chest for back"*). The coach rewrites the programme around your request and explains why.
5. **Save as plan** under the answer turns it into a real plan, with every exercise, set and rep parsed out of the reply, ready to play.

### 📈 3. Analytics: see what your training is doing

<div align="center">
<img src="docs/images/Analytics_page_main_view.png" width="240" alt="Analytics page: profile, Fitness Overview, trends and recent progress">
</div>

Analytics turns your logged sets into answers. At the top is your **athlete card** (level, XP and achievements). Below it:

- **Fitness Overview** opens the body map (more on that below).
- **Trends** summarises your **strength** (change over the last month) and **bodyweight** (current weight and the 4-week change). Tap either for the full graph.
- **Recent progress** shows how far each main lift's estimated 1-rep max moved in the last 30 days, marked *Up*, *Steady* or *Down*, so a stalled lift stands out at once.

#### Strength and bodyweight graphs

<div align="center">
<img src="docs/images/graph_strength_overall_3M.png" width="240" alt="Strength: estimated total of bench, squat and deadlift over 3 months">
<img src="docs/images/graph_strength_bench_3M.png" width="240" alt="Bench press estimated 1RM over 3 months">
<img src="docs/images/graph_strength_squat_6M.png" width="240" alt="Squat estimated 1RM over 6 months">
</div>
<div align="center">
<img src="docs/images/graph_strength_deadlift_1Y.png" width="240" alt="Deadlift estimated 1RM over a year">
<img src="docs/images/bodyweight__graphView.png" width="240" alt="Bodyweight: daily weigh-ins and the trend line">
<img src="docs/images/Bodyweight_graph_logWeightView.png" width="240" alt="Log your weight for today, yesterday or an earlier day">
</div>

- **Strength graph:** estimated 1-rep max for **bench**, **squat** and **deadlift**, or **Overall**, your estimated total of all three, over 1 month, 3 months, 6 months or a year. You see the current value, the change over the period, and the high, low and average. Points are spaced by date, and you can scrub to inspect any day. Because the 1RM is estimated from every set's weight, reps and RPE, you see progress without ever testing a true max.
- **Bodyweight graph:** raw weigh-ins as dots under a **smoothed trend line**, so day-to-day water swings don't hide the real direction of a bulk or a cut.
- **Log weight:** record today, yesterday or any earlier day you forgot.

#### 🫀 Fitness Overview: your body at a glance

An anatomical silhouette (front, back or both) in which every muscle is coloured by one of three models. It shows at a glance what to train, what to rest, and what's falling behind.

**1. Recovery.** Each muscle tracks its last session's volume and intensity. It goes from red (fatigued) through yellow (recovering) to green (recovered) as the hours pass, and **Recovery details** lists every muscle's percentage. Use it to decide whether today is a good day for legs.

<div align="center">
<img src="docs/images/analytics_page_fitness_overview_recovery_1.png" width="240" alt="Recovery map on the front silhouette">
<img src="docs/images/analytics_page_fitness_overview_recovery_2.png" width="240" alt="Recovery details: per-muscle recovery percentages">
</div>

**Daily check-in.** Bodies aren't clocks, so tap **Daily check-in** and answer a few quick questions: hours of sleep, alcohol in the last 24 h, stress, how sore each muscle is, plus an optional note (*"long shift on my feet"*). **Get recovery verdict** lets the AI fine-tune each muscle's estimate within strict bounds.

<div align="center">
<img src="docs/images/FitnessOverview_Recover_RecoveryCheckin_1.png" width="240" alt="Recovery check-in: sleep, alcohol, stress and soreness">
<img src="docs/images/FitnessOverview_Recover_RecoveryCheckin_2.png" width="240" alt="Recovery check-in: soreness per muscle and the verdict button">
</div>

**2. Strength balance.** Each muscle's strength is compared with *your own* average from the last 8 weeks of lifts, rather than with other people. Blue means lagging, green means balanced, red means ahead. You get a **balance score**, concrete tips such as *"Your chest is 35% ahead of your back. Add more rows or pull-ups to even it out."*, and a breakdown of every muscle.

<div align="center">
<img src="docs/images/analytics_page_fitness_overview_balance_strength_1.png" width="240" alt="Strength balance silhouette">
<img src="docs/images/analytics_page_fitness_overview_balance_strength_2.png" width="240" alt="Balance score, what to work on and muscle breakdown">
</div>

**3. Training volume.** Effective sets per muscle per week over the last 4 weeks, where harder sets count more. Each muscle is rated *low*, *adequate* or *high*, with push/pull and quad/hamstring checks, tips on what to add, and a **confidence indicator** showing how much data the verdict rests on.

<div align="center">
<img src="docs/images/analytics_page_fitness_overview_balance_volume_1.png" width="240" alt="Training volume silhouette, front and back">
<img src="docs/images/analytics_page_fitness_overview_balance_volume_2.png" width="240" alt="Weekly effective sets per muscle with confidence">
</div>

**Body measurements.** At the bottom of both Balance tabs. Tap **Add** to log tape measurements (2–3 readings per site, averaged) with a standardised protocol. Athrion uses them three ways:

- It flags **left/right asymmetries** that persist across sessions (*"Your left arm is 3.3% bigger than the right"*).
- It shows **changes and proportions** (shoulders:waist, chest:waist, arm:calf, arm:wrist), with a warning when the waist grows as fast as the limbs.
- After 8+ weeks it **calibrates the volume model** to how your muscles actually respond. Those are the small ×1.08 / ×0.93 factors next to each muscle in the volume list.

<div align="center">
<img src="docs/images/analytics_page_fitness_overview_balance_strength_3.png" width="240" alt="Body measurements: asymmetry, changes and proportions">
</div>

### 🥗 4. Nutrition: fuel your training

<div align="center">
<img src="docs/images/nutrition_page_mainView_1.png" width="240" alt="Nutrition page: daily targets and workout meals">
<img src="docs/images/nutrition_page_mainView_2.png" width="240" alt="Nutrition page, scrolled: more workout meals and the water tracker">
</div>

- **Daily targets.** Calories eaten today, plus **protein, fat and carb goals** worked out from your bodyweight, goal and training days.
- **Workout meals.** Ready-made meal ideas tagged *Bulking*, *Cutting* or *Energy*, each with calories and macros. **Add To Meal Plan** logs a meal for today in one tap; **Explore Plans** jumps to them.
- **Water intake.** A bar pinned to the bottom of the page fills towards a 3 L daily goal; **Add** has quick sizes or a custom amount.

<div align="center">
<img src="docs/images/nutritionpage_addMeal_SearchForFoodView.png" width="240" alt="Add a meal: pick the meal slot and search for food">
<img src="docs/images/nutritionpage_addMeal_FoodResults.png" width="240" alt="Food search results with calories and serving sizes">
</div>

**Add Meal** opens the food search:

1. Pick the slot (**Breakfast**, **Lunch**, **Dinner**, **Snack** or **Smoothie**).
2. Find the food by **typing**, by **voice** (microphone) or by scanning its **barcode** (camera). Results come from the open [Open Food Facts](https://world.openfoodfacts.org) database, localised to your language and country, and ranked so the closest name matches come first. Each shows its calories and serving size, with a filter for verified entries.
3. Tap **+**, choose servings and days, and the calories land on your daily log. **My Meals**, **My Recipes** and **My Foods** keep the things you eat often.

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
        UI["Flutter UI<br/>Home · Workout · Analytics · Nutrition"]
        Models["Deterministic models<br/>1RM · recovery · balance · volume · calibration"]
        Hive[("Hive<br/>local database")]
        Sensors["Pedometer · camera · microphone"]
    end
    subgraph Cloud["☁️ Cloud"]
        Auth["Supabase Auth"]
        PG[("Supabase Postgres<br/>profiles · plans · achievements")]
        Gemini["Google Gemini<br/>chat · tips · recovery · form guides"]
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
| Tests | `flutter_test`: 165 unit and widget tests |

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

`.env` is git-ignored. See [Security notes](docs/TECHNICAL.md#12-security--privacy) before shipping a build.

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
    │   │                       balance, volume, measurements, nutrition,
    │   │                       AI, Supabase…
    │   ├── Theme/            ← light/dark theme, CorelyColors
    │   └── Views/            ← auth, onboarding, home, workout, stats,
    │                           nutrition, settings, AI chat
    ├── assets/               ← fonts, icons, anatomy SVGs, plan images
    ├── supabase/migrations/  ← SQL migrations
    └── test/                 ← unit & widget tests
```

---

## 🙏 Credits

- Exercise data, photos and descriptions from **[wger](https://wger.de)** (CC-BY-SA).
- Food data from **[Open Food Facts](https://world.openfoodfacts.org)** (Open Database License).
- AI by **Google Gemini**. Backend by **Supabase**.

<div align="center">
<sub>Built with Flutter · Athrion: your AI coach, your progress, unlimited.</sub>
</div>
