-- Finanze di famiglia: conti, categorie (con budget), movimenti, pagamenti ricorrenti.
-- Tutto in comune: chiunque abbia fatto login vede e modifica tutto.
-- (applicato col connettore Supabase il 2026-12-11)

create table if not exists public.fin_accounts (
  id bigint generated always as identity primary key,
  name text not null check (char_length(name) between 1 and 40),
  icon text not null default '🏦',
  owner uuid references auth.users on delete set null,
  initial_balance numeric(12,2) not null default 0,
  sort int not null default 0,
  archived boolean not null default false,
  created_at timestamptz not null default now()
);

create table if not exists public.fin_categories (
  id bigint generated always as identity primary key,
  type text not null check (type in ('out', 'in')),
  name text not null check (char_length(name) between 1 and 40),
  icon text not null default '📦',
  grp text,                                   -- es. 'Bollette'
  budget numeric(12,2) check (budget is null or budget >= 0),
  sort int not null default 0,
  archived boolean not null default false,
  created_at timestamptz not null default now()
);

-- Pagamenti/entrate ricorrenti: l'app li propone, ma diventano movimenti solo con l'ok
create table if not exists public.fin_templates (
  id bigint generated always as identity primary key,
  name text not null check (char_length(name) between 1 and 60),
  type text not null default 'out' check (type in ('out', 'in')),
  category_id bigint references public.fin_categories on delete set null,
  account_id bigint references public.fin_accounts on delete set null,
  amount numeric(12,2) check (amount is null or amount > 0),   -- importo proposto (ultimo usato)
  monthly boolean not null default false,                      -- true = da confermare ogni mese; false = senza data fissa
  day_of_month int check (day_of_month between 1 and 31),
  active boolean not null default true,
  created_at timestamptz not null default now()
);

create table if not exists public.fin_tx (
  id bigint generated always as identity primary key,
  type text not null check (type in ('out', 'in', 'transfer')),
  amount numeric(12,2) not null check (amount > 0),
  day date not null default current_date,
  account_id bigint references public.fin_accounts on delete set null,
  to_account_id bigint references public.fin_accounts on delete set null,  -- solo per i giroconti
  category_id bigint references public.fin_categories on delete set null,
  template_id bigint references public.fin_templates on delete set null,
  note text check (char_length(note) <= 200),
  created_by uuid default auth.uid() references auth.users on delete set null,
  created_at timestamptz not null default now(),
  check (type <> 'transfer' or (to_account_id is not null and to_account_id <> account_id))
);
create index if not exists fin_tx_day on public.fin_tx (day);

grant select, insert, update, delete on public.fin_accounts, public.fin_categories, public.fin_templates, public.fin_tx to authenticated;
grant usage, select on all sequences in schema public to authenticated;
revoke all on public.fin_accounts, public.fin_categories, public.fin_templates, public.fin_tx from anon;

alter table public.fin_accounts   enable row level security;
alter table public.fin_categories enable row level security;
alter table public.fin_templates  enable row level security;
alter table public.fin_tx         enable row level security;
create policy "condiviso" on public.fin_accounts   for all to authenticated using (true) with check (true);
create policy "condiviso" on public.fin_categories for all to authenticated using (true) with check (true);
create policy "condiviso" on public.fin_templates  for all to authenticated using (true) with check (true);
create policy "condiviso" on public.fin_tx         for all to authenticated using (true) with check (true);

alter publication supabase_realtime add table public.fin_tx;

-- Dati iniziali (solo se le tabelle sono vuote)
insert into public.fin_accounts (name, icon, owner, sort)
select v.name, v.icon, (select id from auth.users where email = v.email), v.sort
from (values ('Conto Jessi', '👩', 'jessicarandazzo93@gmail.com', 1),
             ('Conto Fabrizio', '👨', 'f.emanuele90@icloud.com', 2),
             ('Contanti', '💵', null, 3)) as v(name, icon, email, sort)
where not exists (select 1 from public.fin_accounts);

insert into public.fin_categories (type, name, icon, grp, sort)
select v.type, v.name, v.icon, v.grp, v.sort
from (values
  ('out', 'Mutuo', '🏠', null, 1),
  ('out', 'Luce', '💡', 'Bollette', 10), ('out', 'Gas', '🔥', 'Bollette', 11), ('out', 'Acqua', '💧', 'Bollette', 12),
  ('out', 'Internet', '🌐', 'Bollette', 13), ('out', 'Telefoni', '📱', 'Bollette', 14), ('out', 'Tari', '🗑️', 'Bollette', 15),
  ('out', 'Spesa alimentare', '🛒', null, 20), ('out', 'Piccole spese', '🥖', null, 21),
  ('out', 'Bambini', '👶', null, 30), ('out', 'Scuola e asilo', '🎒', null, 31),
  ('out', 'Salute e farmaci', '💊', null, 40), ('out', 'Auto e carburante', '🚗', null, 50), ('out', 'Assicurazioni', '🛡️', null, 51),
  ('out', 'Casa e manutenzione', '🔧', null, 55), ('out', 'Abbigliamento', '👕', null, 60), ('out', 'Svago e uscite', '🎉', null, 70),
  ('out', 'Regali', '🎁', null, 71), ('out', 'Abbonamenti', '📺', null, 72), ('out', 'Tasse', '🧾', null, 80),
  ('out', 'Imprevisti', '⚠️', null, 90), ('out', 'Altro', '📦', null, 99),
  ('in', 'Stipendio Jessi', '💼', null, 1), ('in', 'Stipendio Fabrizio', '💼', null, 2), ('in', 'Assegno unico', '👶', null, 3),
  ('in', 'Rimborsi', '↩️', null, 4), ('in', 'Regali ricevuti', '🎁', null, 5), ('in', 'Altre entrate', '📦', null, 99)
) as v(type, name, icon, grp, sort)
where not exists (select 1 from public.fin_categories);

-- Ricorrenti di partenza: importi vuoti, li completate voi alla prima conferma
insert into public.fin_templates (name, type, category_id, account_id, monthly)
select v.name, v.type, (select id from public.fin_categories c where c.name = v.cat), (select id from public.fin_accounts a where a.name = v.acc), v.monthly
from (values
  ('Mutuo', 'out', 'Mutuo', null, true),
  ('Stipendio Jessi', 'in', 'Stipendio Jessi', 'Conto Jessi', true),
  ('Stipendio Fabrizio', 'in', 'Stipendio Fabrizio', 'Conto Fabrizio', true),
  ('Bolletta luce', 'out', 'Luce', null, false),
  ('Bolletta gas', 'out', 'Gas', null, false),
  ('Bolletta acqua', 'out', 'Acqua', null, false),
  ('Internet', 'out', 'Internet', null, false),
  ('Telefoni', 'out', 'Telefoni', null, false),
  ('Tari', 'out', 'Tari', null, false)
) as v(name, type, cat, acc, monthly)
where not exists (select 1 from public.fin_templates);
