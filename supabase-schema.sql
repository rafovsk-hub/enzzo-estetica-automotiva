-- ============================================================
-- Enzzo Estética Automotiva — schema completo do Supabase
-- Como usar: Supabase Dashboard → SQL Editor → New query →
-- cole este arquivo inteiro → Run. Pode rodar de novo sem
-- duplicar dados (idempotente).
-- Depois de rodar: Authentication → Providers → Email →
-- desative "Confirm email" (ou confirme o e-mail do 1º cadastro).
-- O PRIMEIRO cadastro feito no site vira administrador
-- automaticamente; os seguintes ficam pendentes até aprovação.
-- ============================================================

create extension if not exists pgcrypto;

-- ---------- Tabelas ----------
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  nome text not null default '',
  email text not null default '',
  role text not null default 'pendente' check (role in ('admin','funcionario','pendente')),
  permissions jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);
-- Para bancos já criados antes das permissões por área:
alter table public.profiles add column if not exists permissions jsonb not null default '{}'::jsonb;

create table if not exists public.packages (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  description text not null default '',
  price numeric(10,2) not null default 0 check (price >= 0),
  duration_minutes int not null default 60 check (duration_minutes > 0),
  active boolean not null default true,
  image_url text,
  whatsapp_message text,
  sort_order int not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.packages add column if not exists whatsapp_message text;

create table if not exists public.bookings (
  id uuid primary key default gen_random_uuid(),
  package_id uuid references public.packages(id) on delete set null,
  package_name text not null default '',
  customer_name text not null,
  whatsapp text not null default '',
  vehicle text not null default '',
  plate text not null default '',
  booking_date date not null default current_date,
  booking_time time,
  status text not null default 'pendente'
    check (status in ('pendente','aprovado','agendado','concluido','cancelado','nao_aprovado')),
  price numeric(10,2) not null default 0 check (price >= 0),
  payment_status text not null default 'pendente' check (payment_status in ('pendente','pago')),
  payment_method text not null default '',
  source text not null default 'página pública',
  notes text not null default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.finance_categories (
  id uuid primary key default gen_random_uuid(),
  kind text not null check (kind in ('entrada','saida')),
  name text not null,
  created_at timestamptz not null default now()
);
create unique index if not exists finance_categories_kind_name_uidx
  on public.finance_categories (kind, lower(name));

create table if not exists public.finance_entries (
  id uuid primary key default gen_random_uuid(),
  kind text not null check (kind in ('entrada','saida')),
  category text not null default '',
  description text not null,
  amount numeric(10,2) not null check (amount > 0),
  entry_date date not null default current_date,
  method text not null default '',
  package_name text not null default '',
  booking_id uuid unique references public.bookings(id) on delete set null,
  created_at timestamptz not null default now()
);

create table if not exists public.settings (
  key text primary key,
  value jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now()
);

-- ---------- Funções auxiliares (RLS) ----------
create or replace function public.is_admin()
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.profiles where id = auth.uid() and role = 'admin');
$$;

create or replace function public.is_staff()
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.profiles where id = auth.uid() and role in ('admin','funcionario'));
$$;

-- ---------- Primeiro cadastro vira admin ----------
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles (id, nome, email, role)
  values (
    new.id,
    coalesce(new.raw_user_meta_data->>'nome', new.raw_user_meta_data->>'name', ''),
    coalesce(new.email, ''),
    case when exists (select 1 from public.profiles where role = 'admin')
         then 'pendente' else 'admin' end
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- ---------- updated_at automático ----------
create or replace function public.touch_updated_at()
returns trigger language plpgsql as $$
begin new.updated_at = now(); return new; end;
$$;

drop trigger if exists packages_touch on public.packages;
create trigger packages_touch before update on public.packages
  for each row execute function public.touch_updated_at();
drop trigger if exists bookings_touch on public.bookings;
create trigger bookings_touch before update on public.bookings
  for each row execute function public.touch_updated_at();
drop trigger if exists settings_touch on public.settings;
create trigger settings_touch before update on public.settings
  for each row execute function public.touch_updated_at();

-- ---------- RLS ----------
alter table public.profiles enable row level security;
alter table public.packages enable row level security;
alter table public.bookings enable row level security;
alter table public.finance_categories enable row level security;
alter table public.finance_entries enable row level security;
alter table public.settings enable row level security;

-- profiles: cada um vê o próprio; admin vê/gerencia todos
drop policy if exists profiles_select on public.profiles;
create policy profiles_select on public.profiles for select
  using (id = auth.uid() or public.is_admin());
drop policy if exists profiles_insert_own on public.profiles;
create policy profiles_insert_own on public.profiles for insert
  with check (id = auth.uid() and role = 'pendente');
drop policy if exists profiles_update_admin on public.profiles;
create policy profiles_update_admin on public.profiles for update
  using (public.is_admin()) with check (public.is_admin());
drop policy if exists profiles_delete_admin on public.profiles;
create policy profiles_delete_admin on public.profiles for delete
  using (public.is_admin());

-- packages: público vê os visíveis; equipe vê e edita todos
drop policy if exists packages_select on public.packages;
create policy packages_select on public.packages for select
  using (active = true or public.is_staff());
drop policy if exists packages_insert_staff on public.packages;
create policy packages_insert_staff on public.packages for insert
  with check (public.is_staff());
drop policy if exists packages_update_staff on public.packages;
create policy packages_update_staff on public.packages for update
  using (public.is_staff()) with check (public.is_staff());
drop policy if exists packages_delete_admin on public.packages;
create policy packages_delete_admin on public.packages for delete
  using (public.is_admin());

-- bookings: público só cria pedido pendente; equipe lê/edita; admin exclui
drop policy if exists bookings_insert_public on public.bookings;
create policy bookings_insert_public on public.bookings for insert
  with check (
    public.is_staff()
    or (status = 'pendente' and payment_status = 'pendente' and source = 'página pública')
  );
drop policy if exists bookings_select_staff on public.bookings;
create policy bookings_select_staff on public.bookings for select
  using (public.is_staff());
drop policy if exists bookings_update_staff on public.bookings;
create policy bookings_update_staff on public.bookings for update
  using (public.is_staff()) with check (public.is_staff());
drop policy if exists bookings_delete_admin on public.bookings;
create policy bookings_delete_admin on public.bookings for delete
  using (public.is_admin());

-- financeiro: equipe lê/lança/edita; só admin exclui lançamento
drop policy if exists finance_entries_select_staff on public.finance_entries;
create policy finance_entries_select_staff on public.finance_entries for select
  using (public.is_staff());
drop policy if exists finance_entries_insert_staff on public.finance_entries;
create policy finance_entries_insert_staff on public.finance_entries for insert
  with check (public.is_staff());
drop policy if exists finance_entries_update_staff on public.finance_entries;
create policy finance_entries_update_staff on public.finance_entries for update
  using (public.is_staff()) with check (public.is_staff());
drop policy if exists finance_entries_delete_admin on public.finance_entries;
create policy finance_entries_delete_admin on public.finance_entries for delete
  using (public.is_admin());

drop policy if exists finance_categories_select_staff on public.finance_categories;
create policy finance_categories_select_staff on public.finance_categories for select
  using (public.is_staff());
drop policy if exists finance_categories_insert_staff on public.finance_categories;
create policy finance_categories_insert_staff on public.finance_categories for insert
  with check (public.is_staff());
drop policy if exists finance_categories_delete_staff on public.finance_categories;
create policy finance_categories_delete_staff on public.finance_categories for delete
  using (public.is_staff());

-- settings: dados da loja (key='biz') são públicos; resto só admin
drop policy if exists settings_select on public.settings;
create policy settings_select on public.settings for select
  using (key = 'biz' or public.is_admin());
drop policy if exists settings_insert_admin on public.settings;
create policy settings_insert_admin on public.settings for insert
  with check (public.is_admin());
drop policy if exists settings_update_admin on public.settings;
create policy settings_update_admin on public.settings for update
  using (public.is_admin()) with check (public.is_admin());
drop policy if exists settings_delete_admin on public.settings;
create policy settings_delete_admin on public.settings for delete
  using (public.is_admin());

-- ---------- Permissões de tabela (o RLS acima é quem manda) ----------
grant usage on schema public to anon, authenticated;
grant select on public.packages to anon, authenticated;
grant insert on public.bookings to anon, authenticated;
grant select on public.settings to anon, authenticated;
grant select, insert, update, delete on
  public.profiles, public.packages, public.bookings,
  public.finance_categories, public.finance_entries, public.settings
  to authenticated;

-- ---------- Seed: pacotes reais da Enzzo ----------
insert into public.packages (name, description, price, duration_minutes, active, sort_order)
select v.name, v.description, v.price, v.duration_minutes, true, v.sort_order
from (values
  ('Interior', 'Aspiração completa, limpeza de painel, console, vidros internos e tapetes.', 25, 45, 1),
  ('Exterior', 'Lavagem externa completa com espuma, rodas, caixas de roda e secagem.', 25, 45, 2),
  ('Interior e Exterior', 'Lavagem completa por dentro e por fora: aspiração, painel, vidros, espuma e secagem.', 50, 90, 3),
  ('Interior e Exterior + Cera', 'Lavagem completa com aplicação de cera para brilho e proteção da pintura.', 60, 120, 4),
  ('Interior e Exterior + Cera + Silicone de Plásticos', 'O pacote mais completo: lavagem total, cera na pintura e silicone revitalizador nos plásticos.', 65, 150, 5),
  ('MOTO — Serviço Completo', 'Lavagem completa da moto: carenagem, rodas, partes aparentes do motor e secagem com acabamento.', 40, 60, 6)
) as v(name, description, price, duration_minutes, sort_order)
where not exists (select 1 from public.packages p where p.name = v.name);

-- ---------- Seed: categorias financeiras ----------
insert into public.finance_categories (kind, name) values
  ('entrada','Lavagem'), ('entrada','Pacote mensal'),
  ('entrada','Serviço extra'), ('entrada','Outro recebimento'),
  ('saida','Insumos e produtos'), ('saida','Shampoo e cera'),
  ('saida','Silicone e revitalizadores'), ('saida','Panos e equipamentos'),
  ('saida','Água e energia'), ('saida','Aluguel'),
  ('saida','Diária de ajudante'), ('saida','Combustível'),
  ('saida','Manutenção'), ('saida','Outra despesa')
on conflict (kind, lower(name)) do nothing;

-- ---------- Seed: dados da loja (endereço/horário a confirmar) ----------
insert into public.settings (key, value) values
  ('biz', '{"name":"Enzzo Estética Automotiva","whats":"(14) 99709-6063","hours":"","address":""}'::jsonb)
on conflict (key) do nothing;
