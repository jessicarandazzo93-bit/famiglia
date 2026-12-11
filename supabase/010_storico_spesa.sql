-- Storico di quello che si compra, per i suggerimenti mentre si scrive (applicato col connettore il 2026-12-11)
create table if not exists public.shopping_history (
  key text primary key,                -- nome in minuscolo, per non avere doppioni
  name text not null,                  -- come l'avete scritto l'ultima volta
  times int not null default 1,
  last_at timestamptz not null default now()
);
grant select, delete on public.shopping_history to authenticated;
revoke all on public.shopping_history from anon;
alter table public.shopping_history enable row level security;
create policy "leggibile" on public.shopping_history for select to authenticated using (true);
create policy "eliminabile" on public.shopping_history for delete to authenticated using (true);

create or replace function public.log_shopping_history() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into public.shopping_history (key, name) values (lower(btrim(new.name)), btrim(new.name))
  on conflict (key) do update set name = excluded.name, times = shopping_history.times + 1, last_at = now();
  return new;
end $$;
revoke execute on function public.log_shopping_history() from public, anon, authenticated;
create trigger shopping_history_log after insert on public.shopping_items for each row execute function public.log_shopping_history();

insert into public.shopping_history (key, name, times, last_at)
select lower(btrim(name)), max(btrim(name)), count(*), max(created_at)
from public.shopping_items where category <> 'dieta'
group by lower(btrim(name))
on conflict (key) do nothing;
