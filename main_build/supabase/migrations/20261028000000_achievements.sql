-- Shared achievement catalog: the same for every user.
-- The app reads this table on launch and caches it; progress and unlocks
-- are computed on-device from each user's own workout history.
--
-- metric must be one of the names in kAchievementMetrics
-- (lib/Models/achievement.dart). Rows with a metric the installed app
-- doesn't know are skipped, so you can add rows for future metrics safely.
-- icon must be one of kAchievementIcons; unknown names show a trophy.
--
-- Never rename or delete a shipped id: users' unlocks are stored by id.
-- To retire one, set active = false (users who have it keep it + its XP).

create table if not exists public.achievements (
  id              text primary key,
  title           text not null,
  description     text not null default '',
  metric          text not null,
  target          integer not null check (target > 0),
  xp              integer not null default 0 check (xp >= 0),
  icon            text not null default 'trophy',
  color           text not null default '#F5C060',
  show_as_percent boolean not null default false,
  sort_order      integer not null default 0,
  active          boolean not null default true,
  created_at      timestamptz not null default now()
);

-- Everyone (signed in or not) can read the catalog; nobody can write it
-- from the app. Edit it in the dashboard / SQL editor only.
alter table public.achievements enable row level security;

drop policy if exists "achievements are readable by everyone" on public.achievements;
create policy "achievements are readable by everyone"
  on public.achievements for select
  to anon, authenticated
  using (true);

-- Seed: the 10 achievements already built into the app (same ids, so
-- nobody loses an unlock).
insert into public.achievements
  (id, title, description, metric, target, xp, icon, color, show_as_percent, sort_order)
values
  ('first_workout',  'First Step',      'Complete your very first workout',               'total_workouts',       1,     100,  'flag',     '#68C87A', false, 10),
  ('xp_starter',     'XP Starter',      'Earn your first 100 XP',                         'total_xp',             100,   50,   'bolt',     '#F5C060', false, 20),
  ('streak_7',       'Consistency',     'Work out 7 days in a row',                       'best_streak',          7,     300,  'calendar', '#81B4F5', false, 30),
  ('workouts_100',   'Century Club',    'Complete 100 workouts total',                    'total_workouts',       100,   500,  'dumbbell', '#2979FF', false, 40),
  ('streak_30',      'Iron Will',       'Maintain a 30-day workout streak',               'best_streak',          30,    1000, 'fire',     '#F0A050', false, 50),
  ('level_5',        'Level Up',        'Reach Level 5',                                  'level',                5,     250,  'arrow_up', '#68C87A', false, 60),
  ('xp_10000',       'XP King',         'Earn 10,000 XP in total',                        'total_xp',             10000, 2000, 'trophy',   '#F5C060', false, 70),
  ('cardio_50',      'Cardio Beast',    'Complete 50 cardio sessions',                    'cardio_sessions',      50,    400,  'run',      '#81B4F5', false, 80),
  ('deadlift_2x_bw', 'Strength Legend', 'Deadlift twice your bodyweight (estimated 1RM)', 'deadlift_2x_bw_pct',   100,   750,  'strength', '#2979FF', true,  90),
  ('early_bird',     'Early Bird',      'Finish a workout before 7 AM',                   'early_bird_sessions',  1,     150,  'sun',      '#F0A050', false, 100)
on conflict (id) do nothing;
