# Athrion: Flutter app (`main_build`)

This folder is the Flutter project for **Athrion — AI Coach** (codename *Corely*).

- **Product overview, features and screenshots:** [../README.md](../README.md)
- **Architecture, algorithms and backend:** [../docs/TECHNICAL.md](../docs/TECHNICAL.md)

## Quick start

```bash
flutter pub get
cp .env.example .env      # fill in SUPABASE_URL, SUPABASE_ANON_KEY, GEMINI_API_KEY
flutter run
```

## Everyday commands

| Task | Command |
|---|---|
| Static analysis | `flutter analyze` |
| All tests | `flutter test` |
| One test file | `flutter test test/muscle_balance_test.dart` |
| Run on Windows / Android | `flutter run -d windows` · `flutter run -d <device-id>` |
| Apply DB migrations | `supabase db push` (or paste `supabase/migrations/*.sql` into the SQL editor) |

## Where things live

| Path | What |
|---|---|
| `lib/main.dart` | Startup: `.env`, Hive, Supabase, service init, sample data |
| `lib/data/` | Services and pure models: tracking, recovery, balance, volume, measurements, weight log, AI, Supabase, achievements |
| `lib/Models/` | `MuscleGroup` (+ SVG ids), `ExerciseMuscleResolver`, achievements, profile, food |
| `lib/Views/` | Screens: `auth/`, `on_boarding/`, `main_app/{home,workout,stats,nutrition,settings}`, AI chat |
| `assets/img/anatomy/` | Front/back anatomy SVGs, recoloured at runtime |
| `supabase/migrations/` | SQL migrations (achievements catalog) |
| `test/` | Unit and widget tests |

## Sample data

While the analytics features are being built, `kUseMockData = true` in `lib/data/mock_data_service.dart` seeds a year of realistic history. On the first launch it also deletes data that was entered by hand earlier, once only. Set it to `false` to remove all sample data on the next launch. See [TECHNICAL.md §11](../docs/TECHNICAL.md#11-sample-data-mode).
