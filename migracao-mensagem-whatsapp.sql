-- Enzzo Estética Automotiva — mensagem do WhatsApp personalizada por pacote
-- Rode no Supabase Dashboard → SQL Editor → New query → Run (1 vez).
alter table public.packages add column if not exists whatsapp_message text;
