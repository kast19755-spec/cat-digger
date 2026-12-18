create table if not exists public.cat_digger_leaderboard (
  player_id uuid primary key references auth.users(id) on delete cascade,
  nickname text not null check (char_length(btrim(nickname)) between 2 and 16),
  deepest integer not null default 0 check (deepest between 0 and 1000000000),
  total_earned bigint not null default 0 check (total_earned between 0 and 1000000000000000),
  best_rarity smallint not null default 0 check (best_rarity between 0 and 4),
  updated_at timestamptz not null default now()
);

alter table public.cat_digger_leaderboard enable row level security;

drop policy if exists "Anyone can read cat digger scores" on public.cat_digger_leaderboard;
create policy "Anyone can read cat digger scores"
  on public.cat_digger_leaderboard
  for select
  to anon, authenticated
  using (true);

revoke all on table public.cat_digger_leaderboard from anon, authenticated;
grant select (nickname, deepest, total_earned, best_rarity)
  on table public.cat_digger_leaderboard to anon, authenticated;

create index if not exists cat_digger_leaderboard_depth_idx
  on public.cat_digger_leaderboard (deepest desc, nickname);
create index if not exists cat_digger_leaderboard_earnings_idx
  on public.cat_digger_leaderboard (total_earned desc, nickname);
create index if not exists cat_digger_leaderboard_rarity_idx
  on public.cat_digger_leaderboard (best_rarity desc, nickname);

create or replace function public.submit_cat_digger_score(
  p_nickname text,
  p_deepest integer,
  p_total_earned bigint,
  p_best_rarity smallint
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  current_player_id uuid := auth.uid();
begin
  if current_player_id is null then
    raise exception 'Sign in is required';
  end if;

  if p_nickname is null
    or p_nickname <> btrim(p_nickname)
    or char_length(p_nickname) not between 2 and 16 then
    raise exception 'Nickname must be between 2 and 16 characters';
  end if;

  if p_deepest is null or p_deepest not between 0 and 1000000000
    or p_total_earned is null or p_total_earned not between 0 and 1000000000000000
    or p_best_rarity is null or p_best_rarity not between 0 and 4 then
    raise exception 'Invalid score';
  end if;

  insert into public.cat_digger_leaderboard as existing (
    player_id, nickname, deepest, total_earned, best_rarity, updated_at
  )
  values (
    current_player_id, p_nickname, p_deepest, p_total_earned, p_best_rarity, now()
  )
  on conflict (player_id) do update set
    nickname = excluded.nickname,
    deepest = greatest(existing.deepest, excluded.deepest),
    total_earned = greatest(existing.total_earned, excluded.total_earned),
    best_rarity = greatest(existing.best_rarity, excluded.best_rarity),
    updated_at = now();
end;
$$;

revoke all on function public.submit_cat_digger_score(text, integer, bigint, smallint) from public, anon;
grant execute on function public.submit_cat_digger_score(text, integer, bigint, smallint) to authenticated;
