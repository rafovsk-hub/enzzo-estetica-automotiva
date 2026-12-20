-- Enzzo Estética Automotiva — permissões por área e cadastro oculto
-- Rode no Supabase Dashboard → SQL Editor → New query → Run (1 vez).
alter table public.profiles add column if not exists permissions jsonb not null default '{}'::jsonb;
