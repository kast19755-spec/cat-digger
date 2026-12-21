-- Необязательно: расширяет таблицу рекордов под 12 редкостей и огромные суммы монет.
-- Выполни в Supabase → SQL Editor, затем добавь в site/supabase-config.js строку  schemaV2: true
alter table public.cat_digger_leaderboard drop constraint if exists cat_digger_leaderboard_total_earned_check;
alter table public.cat_digger_leaderboard drop constraint if exists cat_digger_leaderboard_best_rarity_check;
alter table public.cat_digger_leaderboard add constraint cat_digger_leaderboard_total_earned_check check (total_earned between 0 and 9000000000000000000);
alter table public.cat_digger_leaderboard add constraint cat_digger_leaderboard_best_rarity_check check (best_rarity between 0 and 20);

create or replace function public.submit_cat_digger_score(
  p_nickname text, p_deepest integer, p_total_earned bigint, p_best_rarity smallint
) returns void language plpgsql security definer set search_path = '' as $$
declare current_player_id uuid := auth.uid();
begin
  if current_player_id is null then raise exception 'Sign in is required'; end if;
  if p_nickname is null or p_nickname <> btrim(p_nickname) or char_length(p_nickname) not between 2 and 16 then
    raise exception 'Nickname must be between 2 and 16 characters'; end if;
  if p_deepest is null or p_deepest not between 0 and 1000000000
    or p_total_earned is null or p_total_earned not between 0 and 9000000000000000000
    or p_best_rarity is null or p_best_rarity not between 0 and 20 then
    raise exception 'Invalid score'; end if;
  insert into public.cat_digger_leaderboard as existing (player_id, nickname, deepest, total_earned, best_rarity, updated_at)
  values (current_player_id, p_nickname, p_deepest, p_total_earned, p_best_rarity, now())
  on conflict (player_id) do update set
    nickname = excluded.nickname,
    deepest = greatest(existing.deepest, excluded.deepest),
    total_earned = greatest(existing.total_earned, excluded.total_earned),
    best_rarity = greatest(existing.best_rarity, excluded.best_rarity),
    updated_at = now();
end; $$;
