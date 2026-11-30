-- Kervanya çevrim içi şeması: bulut kayıt, günün bulmacası skorları, arkadaşla yarış.
-- Oyuncular anonim oturumla girer (auth.users); her satır sahibinin auth.uid() değeriyle korunur.

-- 1) Bulut kayıt: oyuncu başına tek satır, oyunun kayıt sözlüğü jsonb olarak.
create table if not exists public.saves (
  user_id uuid primary key references auth.users (id) on delete cascade,
  data jsonb not null,
  progress int not null default 0,          -- son tamamlanan bölüm (çakışmada hangisi ileride, görmek için)
  updated_at timestamptz not null default now()
);
alter table public.saves enable row level security;
drop policy if exists "saves_own_select" on public.saves;
drop policy if exists "saves_own_insert" on public.saves;
drop policy if exists "saves_own_update" on public.saves;
create policy "saves_own_select" on public.saves for select to authenticated using (user_id = auth.uid());
create policy "saves_own_insert" on public.saves for insert to authenticated with check (user_id = auth.uid());
create policy "saves_own_update" on public.saves for update to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());
grant select, insert, update on public.saves to authenticated;

-- 2) Günün bulmacası: gün başına oyuncu başına en iyi (en az) hamle.
create table if not exists public.daily_scores (
  day date not null,
  user_id uuid not null references auth.users (id) on delete cascade,
  name text not null default 'Kervancı' check (char_length(name) between 1 and 20),
  moves int not null check (moves between 1 and 200),
  created_at timestamptz not null default now(),
  primary key (day, user_id)
);
alter table public.daily_scores enable row level security;
drop policy if exists "daily_read" on public.daily_scores;
create policy "daily_read" on public.daily_scores for select to authenticated using (true);
grant select on public.daily_scores to authenticated;

-- Skor yalnız bu fonksiyonla yazılır: gün bugün ya da dün olmalı (saat dilimi payı),
-- daha iyi skor eskisinin yerine geçer. Döndürdüğü: oyuncunun o günkü sırası ve toplam oyuncu.
create or replace function public.submit_daily(p_day date, p_moves int, p_name text)
returns table (rank int, total int, best int)
language plpgsql security definer set search_path = public as $$
declare uid uuid := auth.uid();
begin
  if uid is null then raise exception 'oturum yok'; end if;
  if p_day < (now() at time zone 'utc')::date - 1 or p_day > (now() at time zone 'utc')::date + 1 then
    raise exception 'geçersiz gün';
  end if;
  if p_moves < 1 or p_moves > 200 then raise exception 'geçersiz hamle'; end if;
  insert into daily_scores (day, user_id, name, moves)
  values (p_day, uid, left(coalesce(nullif(trim(p_name), ''), 'Kervancı'), 20), p_moves)
  on conflict (day, user_id) do update
    set moves = least(daily_scores.moves, excluded.moves),
        name = excluded.name,
        created_at = case when excluded.moves < daily_scores.moves then now() else daily_scores.created_at end;
  return query
    select (select count(*)::int + 1 from daily_scores d
              where d.day = p_day and (d.moves < s.moves or (d.moves = s.moves and d.created_at < s.created_at))),
           (select count(*)::int from daily_scores d where d.day = p_day),
           s.moves
    from daily_scores s where s.day = p_day and s.user_id = uid;
end $$;
revoke all on function public.submit_daily(date, int, text) from public;
grant execute on function public.submit_daily(date, int, text) to authenticated;

-- 3) Arkadaşla yarış: bir oyuncu bölümü oynar, kod paylaşır; diğerleri aynı bölümü oynayıp sonucunu ekler.
create table if not exists public.races (
  code text primary key check (code ~ '^[A-Z2-9]{6}$'),
  creator uuid not null references auth.users (id) on delete cascade,
  level_index int not null check (level_index between 0 and 999),
  created_at timestamptz not null default now()
);
create table if not exists public.race_entries (
  code text not null references public.races (code) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  name text not null default 'Kervancı' check (char_length(name) between 1 and 20),
  moves int not null check (moves between 1 and 200),
  stars int not null check (stars between 0 and 3),
  actions jsonb,                               -- hayalet tekrar için hamle listesi
  created_at timestamptz not null default now(),
  primary key (code, user_id)
);
alter table public.races enable row level security;
alter table public.race_entries enable row level security;
drop policy if exists "races_read" on public.races;
drop policy if exists "races_create" on public.races;
drop policy if exists "entries_read" on public.race_entries;
drop policy if exists "entries_write" on public.race_entries;
drop policy if exists "entries_update" on public.race_entries;
create policy "races_read" on public.races for select to authenticated using (true);
create policy "races_create" on public.races for insert to authenticated with check (creator = auth.uid());
create policy "entries_read" on public.race_entries for select to authenticated using (true);
create policy "entries_write" on public.race_entries for insert to authenticated with check (user_id = auth.uid());
create policy "entries_update" on public.race_entries for update to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());
grant select, insert on public.races to authenticated;
grant select, insert, update on public.race_entries to authenticated;

create index if not exists daily_scores_rank on public.daily_scores (day, moves, created_at);
