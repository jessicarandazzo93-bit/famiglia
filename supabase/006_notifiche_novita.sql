-- Notifiche riassuntive quando l'altro aggiorna spesa o cose da fare (applicato col connettore il 2026-10-29).
create table if not exists public.activity (
  id bigint generated always as identity primary key,
  actor uuid references auth.users on delete set null,
  kind text not null check (kind in ('spesa', 'fare')),
  action text not null check (action in ('add', 'done')),
  label text not null,
  created_at timestamptz not null default now(),
  notified boolean not null default false
);
create index if not exists activity_pending on public.activity (created_at) where not notified;
revoke all on public.activity from anon, authenticated;
alter table public.activity enable row level security;

create or replace function public.log_activity() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_table_name = 'shopping_items' and tg_op = 'INSERT' then
    insert into public.activity (actor, kind, action, label) values (auth.uid(), 'spesa', 'add', new.name);
  elsif tg_table_name = 'tasks' and tg_op = 'INSERT' then
    insert into public.activity (actor, kind, action, label) values (auth.uid(), 'fare', 'add', new.title);
  elsif tg_table_name = 'tasks' and tg_op = 'UPDATE' and new.done and not old.done then
    insert into public.activity (actor, kind, action, label) values (auth.uid(), 'fare', 'done', new.title);
  end if;
  return new;
end $$;
revoke execute on function public.log_activity() from public, anon, authenticated;

create trigger shopping_activity after insert on public.shopping_items for each row execute function public.log_activity();
create trigger tasks_activity after insert or update of done on public.tasks for each row execute function public.log_activity();
