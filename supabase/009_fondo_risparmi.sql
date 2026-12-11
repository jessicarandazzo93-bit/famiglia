-- Fondo "da conservare" separato dai soldi da spendere (applicato col connettore Supabase il 2026-12-11)
alter table public.fin_accounts drop constraint if exists fin_accounts_kind_check;
alter table public.fin_accounts add constraint fin_accounts_kind_check check (kind in ('normal', 'credit', 'savings'));
insert into public.fin_accounts (name, icon, kind, owner, sort)
select 'Risparmi Jessi', '🐷', 'savings', (select id from auth.users where email = 'jessicarandazzo93@gmail.com'), 2
where not exists (select 1 from public.fin_accounts where kind = 'savings' and name = 'Risparmi Jessi');
update public.fin_accounts set sort = 3 where name = 'Conto Fabrizio';
update public.fin_accounts set sort = 5 where name = 'Contanti';

-- 2026-12-11: il fondo è di tutti e due
update public.fin_accounts set name = 'Risparmi di famiglia', owner = null where kind = 'savings' and name = 'Risparmi Jessi';
