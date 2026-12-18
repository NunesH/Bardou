-- =====================================================================
--  Controle de Quadros · configuração do banco (Supabase)
--
--  Como usar: Supabase > SQL Editor > New query > cole tudo > Run.
--  Pode rodar de novo sem medo: o script não duplica nem apaga dados.
--  ANTES de rodar, troque os dois e-mails da seção 1.
-- =====================================================================


-- 1) QUEM PODE USAR O PAINEL ------------------------------------------
-- Só e-mails desta lista leem e gravam dados, mesmo que alguém consiga
-- criar uma conta no Supabase por engano.
create table if not exists public.membros (
  email text primary key check (email = lower(email))
);

insert into public.membros (email) values
  ('seu-email@exemplo.com'),        -- << troque pelo seu e-mail de login
  ('email-do-socio@exemplo.com')    -- << troque pelo e-mail do seu sócio
on conflict do nothing;

alter table public.membros enable row level security;
revoke all on public.membros from anon, authenticated;   -- só a função abaixo lê

create or replace function public.eh_membro() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.membros
    where email = lower(coalesce(auth.jwt() ->> 'email', ''))
  )
$$;
revoke all on function public.eh_membro() from public;
grant execute on function public.eh_membro() to authenticated;


-- 2) TABELAS ----------------------------------------------------------
-- "versao" sobe +1 a cada alteração: é ela que impede um sócio de
-- sobrescrever, sem querer, a edição que o outro acabou de fazer.

create table if not exists public.estoque (
  ordem      bigint generated always as identity,   -- ordem de lançamento
  id         uuid primary key default gen_random_uuid(),
  item       text not null unique check (length(trim(item)) > 0),
  tipo       text not null check (tipo in ('kit', 'fixo', 'revenda')),
  custo      numeric(12,2) check (custo is null or custo >= 0),
  inicial    integer       check (inicial is null or inicial >= 0),  -- vazio = sem controle
  versao     integer not null default 1,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  updated_by text
);

create table if not exists public.vendas (
  ordem      bigint generated always as identity,   -- ordem de lançamento
  id          uuid primary key default gen_random_uuid(),
  data        date not null,
  canal       text not null,
  produto     text not null,
  categoria   text,
  valor       numeric(12,2) not null check (valor > 0),
  frete_gratis text not null default 'Não' check (frete_gratis in ('Sim', 'Não')),
  regiao      text,
  frete       numeric(12,2) not null default 0 check (frete >= 0),
  incidente   numeric(12,2) not null default 0 check (incidente >= 0),
  obs         text,
  versao      integer not null default 1,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now(),
  updated_by  text
);

create table if not exists public.gastos (
  ordem      bigint generated always as identity,   -- ordem de lançamento
  id         uuid primary key default gen_random_uuid(),
  data       date not null,
  categoria  text not null,
  descricao  text,
  valor      numeric(12,2) not null check (valor > 0),
  versao     integer not null default 1,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  updated_by text
);

create table if not exists public.entradas (
  ordem      bigint generated always as identity,   -- ordem de lançamento
  id         uuid primary key default gen_random_uuid(),
  data       date not null,
  item       text not null references public.estoque (item) on update cascade,
  qtd        integer not null check (qtd > 0),
  valor      numeric(12,2) not null check (valor > 0),
  versao     integer not null default 1,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  updated_by text
);

-- Histórico: quem mudou o quê e quando (antes e depois de cada alteração).
create table if not exists public.auditoria (
  id          bigint generated always as identity primary key,
  quando      timestamptz not null default now(),
  quem        text,
  tabela      text not null,
  operacao    text not null,
  registro_id uuid,
  antes       jsonb,
  depois      jsonb
);


-- 3) FUNÇÕES DOS GATILHOS --------------------------------------------
create or replace function public.tg_carimbo() returns trigger
language plpgsql set search_path = public as $$
begin
  if tg_op = 'INSERT' then
    new.versao     := 1;
    new.created_at := now();
  else
    new.id         := old.id;          -- o painel não consegue trocar id,
    new.created_at := old.created_at;  -- data de criação
    new.versao     := old.versao + 1;  -- e a versão sobe sozinha
  end if;
  new.updated_at := now();
  new.updated_by := coalesce(auth.jwt() ->> 'email', current_user);
  return new;
end $$;

create or replace function public.tg_auditoria() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'DELETE' then
    insert into public.auditoria (quem, tabela, operacao, registro_id, antes)
    values (coalesce(auth.jwt() ->> 'email', current_user), tg_table_name, tg_op, old.id, to_jsonb(old));
  elsif tg_op = 'UPDATE' then
    insert into public.auditoria (quem, tabela, operacao, registro_id, antes, depois)
    values (coalesce(auth.jwt() ->> 'email', current_user), tg_table_name, tg_op, new.id, to_jsonb(old), to_jsonb(new));
  else
    insert into public.auditoria (quem, tabela, operacao, registro_id, depois)
    values (coalesce(auth.jwt() ->> 'email', current_user), tg_table_name, tg_op, new.id, to_jsonb(new));
  end if;
  return null;
end $$;


-- 4) SEGURANÇA: permissões, RLS e gatilhos ----------------------------
-- Sócios podem ler, incluir e alterar. Ninguém apaga pelo painel
-- (apagar só pelo SQL Editor). Visitantes sem login não acessam nada.
do $$
declare t text;
begin
  foreach t in array array['estoque', 'vendas', 'gastos', 'entradas'] loop
    execute format('alter table public.%I enable row level security', t);

    execute format('drop policy if exists p_select on public.%I', t);
    execute format('drop policy if exists p_insert on public.%I', t);
    execute format('drop policy if exists p_update on public.%I', t);
    execute format('create policy p_select on public.%I for select to authenticated using (public.eh_membro())', t);
    execute format('create policy p_insert on public.%I for insert to authenticated with check (public.eh_membro())', t);
    execute format('create policy p_update on public.%I for update to authenticated using (public.eh_membro()) with check (public.eh_membro())', t);

    execute format('revoke all on public.%I from anon, authenticated', t);
    execute format('grant select, insert, update on public.%I to authenticated', t);

    execute format('drop trigger if exists tg_carimbo on public.%I', t);
    execute format('create trigger tg_carimbo before insert or update on public.%I for each row execute function public.tg_carimbo()', t);
    execute format('drop trigger if exists tg_auditoria on public.%I', t);
    execute format('create trigger tg_auditoria after insert or update or delete on public.%I for each row execute function public.tg_auditoria()', t);
  end loop;
end $$;

alter table public.auditoria enable row level security;
drop policy if exists p_select on public.auditoria;
create policy p_select on public.auditoria for select to authenticated using (public.eh_membro());
revoke all on public.auditoria from anon, authenticated;
grant select on public.auditoria to authenticated;


-- 5) TEMPO REAL: o que um sócio lança aparece na tela do outro -------
do $$
declare t text;
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    foreach t in array array['estoque', 'vendas', 'gastos', 'entradas'] loop
      if not exists (
        select 1 from pg_publication_tables
        where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = t
      ) then
        execute format('alter publication supabase_realtime add table public.%I', t);
      end if;
    end loop;
  end if;
end $$;


-- 6) ESTOQUE INICIAL (só entra se o item ainda não existir) -----------
insert into public.estoque (item, tipo, custo, inicial) values
  ('Quadros (moldura + vidro + protetores)', 'kit',     23,   9),
  ('Impressão',                              'kit',     12,   null),
  ('Caixa',                                  'kit',      5,   3),
  ('Plástico bolha',                         'fixo',     1,   null),
  ('Chaveiro Cubone',                        'revenda', null, 4),
  ('Pokebola Clicker',                       'revenda', null, 6),
  ('Action figure Satoru Gojo',              'revenda', null, 1),
  ('Chaveiro disco de freio',                'revenda', null, 5),
  ('Chaveiro Kunai',                         'revenda', null, 0),
  ('Chaveiro Sharingan',                     'revenda', null, 18)
on conflict (item) do nothing;

-- Resultado esperado ao final: "ok" e a quantidade de itens no estoque.
select 'ok' as status, (select count(*) from public.estoque) as itens_no_estoque;
