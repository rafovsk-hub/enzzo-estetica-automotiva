# Enzzo Estética Automotiva

Site e painel administrativo da Enzzo Estética Automotiva, ligados ao Supabase
(banco de dados + login) e publicados na Cloudflare com deploy automático.

- **Site/painel:** https://enzzo-estetica-automotiva.dhaimons.workers.dev
  (domínio próprio: enzzoesteticaautomotiva.com.br)
- **Código:** `index.html` (arquivo único: página pública + painel do dono)
- **Banco:** Supabase — projeto `enzzo-estetica-automotiva`

## Como funciona

- A página pública carrega os pacotes do banco e o formulário **Pedir horário**
  grava o pedido como **pendente** no painel.
- O dono entra em **Área do dono** (e-mail + senha) e gerencia lavagens,
  pacotes, financeiro, relatórios, pagamentos (pré-integração) e ajustes.
- Concluir uma lavagem recebendo lança a entrada no financeiro automaticamente.
- **O primeiro cadastro vira administrador automaticamente.** Os cadastros
  seguintes ficam pendentes até o administrador aprovar em **Ajustes**
  (aprovar como funcionário, recusar, promover/rebaixar).
- Funcionário usa lavagens, pacotes e financeiro, mas não exclui lançamento
  financeiro nem acessa Pagamentos/Ajustes. Isso é garantido no banco (RLS),
  não só na tela.

## Configuração do banco (uma vez só)

1. No [Supabase](https://supabase.com/dashboard), abra o projeto da Enzzo.
2. **SQL Editor → New query**, cole o conteúdo de
   [`supabase-schema.sql`](supabase-schema.sql) inteiro e clique em **Run**.
   O script é idempotente: pode rodar de novo sem duplicar pacotes/categorias.
   Ele cria as tabelas (`profiles`, `packages`, `bookings`, `finance_entries`,
   `finance_categories`, `settings`), as regras de segurança (RLS), o gatilho
   do primeiro administrador e já cadastra os 6 pacotes reais e as categorias
   financeiras básicas.
3. **Authentication → Providers → Email**: desative **Confirm email**
   (assim o cadastro já entra direto; se deixar ligado, cada pessoa precisa
   confirmar pelo link do e-mail antes de entrar).
4. Abra o site, **Área do dono → Cadastrar** e crie o primeiro acesso
   (nome, e-mail e senha) — ele vira o administrador.

> A chave que vai no `index.html` é a **publishable** (pública). A chave
> secreta (`sb_secret_...` / `service_role`) nunca vai para este repositório.

## Deploy

Este repositório está conectado à Cloudflare: **todo push na branch `main`
publica automaticamente** no endereço acima (e no domínio próprio, assim que
a propagação dos nameservers concluir). Não há comando de build — é o
`index.html` da raiz.

## Serviços

- Lavagem Interior — R$ 25
- Lavagem Exterior — R$ 25
- Lavagem Interior e Exterior — R$ 50
- Interior e Exterior + Cera — R$ 60
- Interior e Exterior + Cera + Silicone de Plásticos — R$ 65
- Moto — Serviço Completo — R$ 40

Agendamento pelo WhatsApp: (14) 99709-6063. Endereço e horários são
preenchidos pelo dono em **Ajustes** e passam a aparecer na página pública
(até lá, a página mostra “a confirmar”).

## Pagamentos automáticos

Mercado Pago, Asaas e Efí estão **pré-integrados**: a configuração salva em
**Pagamentos** fica guardada no banco com a chave secreta mascarada (só os
últimos 4 dígitos). Nenhuma cobrança automática acontece até a conta do dono
ser conectada no servidor, numa próxima etapa. Hoje o cliente paga na
retirada (Pix, cartão ou dinheiro) e o painel lança no financeiro.


