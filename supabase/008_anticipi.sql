-- Conto speciale per i soldi anticipati per altri (es. regalo di gruppo): non è una spesa, è un credito.
-- (applicato col connettore Supabase il 2026-12-11)
alter table public.fin_accounts add column if not exists kind text not null default 'normal';
alter table public.fin_accounts drop constraint if exists fin_accounts_kind_check;
alter table public.fin_accounts add constraint fin_accounts_kind_check check (kind in ('normal', 'credit'));
insert into public.fin_accounts (name, icon, kind, sort)
select 'Da farsi ridare', '🤝', 'credit', 99
where not exists (select 1 from public.fin_accounts where kind = 'credit');
