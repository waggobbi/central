-- =====================================================================
-- NS das operações (lido todo dia dos e-mails "Consolidado <Operação>")
-- Rodar uma vez no Supabase: SQL Editor > New query > colar tudo > Run.
-- Pode ser rodado de novo sem estragar nada (o código do robô continua o mesmo).
-- Precisa que o script 01 já tenha sido rodado (tabela acessos e tem_acesso).
--
-- Como os dados chegam: uma tarefa agendada do Claude lê os e-mails no Outlook
-- e chama a função ns_gravar. Ela só aceita pedidos que tragam o "código do robô"
-- (cabeçalho x-hub-robo). Esse código fica guardado só aqui no banco e nas
-- configurações do Claude; nunca no GitHub.
-- =====================================================================

-- ---------- 1. Um registro por operação por e-mail (dia) ----------
-- operacao   = nome curto do e-mail: araraquara, nordeste-paulista, jaboticabal,
--              centro-rondonia, limeira, jundiai, salto-itu, oeste-saude
-- data_email = data que vem no assunto do e-mail (dados acumulados até o dia anterior)
-- dados      = tudo o que vem no e-mail (resumo, tabelas diárias, CSAT, NPS, Digisac)
create table if not exists public.ns_consolidados (
  operacao     text not null,
  data_email   date not null,
  periodo      text not null default '',
  dados        jsonb not null default '{}'::jsonb,
  gravado_em   timestamptz not null default now(),
  primary key (operacao, data_email)
);
alter table public.ns_consolidados enable row level security;

drop policy if exists "ver NS" on public.ns_consolidados;
create policy "ver NS" on public.ns_consolidados
  for select to authenticated
  using (public.tem_acesso('ns') or public.tem_acesso('apuracao-bonus'));
grant select on public.ns_consolidados to authenticated;
-- Ninguém grava direto pela tela: só a função ns_gravar (abaixo).
revoke insert, update, delete on public.ns_consolidados from anon, authenticated;

-- ---------- 2. Código secreto do robô (ninguém lê pela internet) ----------
create table if not exists public.ns_robo (
  id     int primary key default 1 check (id = 1),
  codigo text not null
);
alter table public.ns_robo enable row level security;
revoke all on public.ns_robo from anon, authenticated;

insert into public.ns_robo (id, codigo)
values (1, replace(gen_random_uuid()::text, '-', '') || replace(gen_random_uuid()::text, '-', ''))
on conflict (id) do nothing;

-- ---------- 3. Registro de cada execução da tarefa ----------
create table if not exists public.ns_execucoes (
  id        bigint generated always as identity primary key,
  em        timestamptz not null default now(),
  resumo    text not null default ''
);
alter table public.ns_execucoes enable row level security;
drop policy if exists "ver execuções NS" on public.ns_execucoes;
create policy "ver execuções NS" on public.ns_execucoes
  for select to authenticated using (public.tem_acesso('ns'));
grant select on public.ns_execucoes to authenticated;
revoke insert, update, delete on public.ns_execucoes from anon, authenticated;

-- ---------- 4. Função que o robô chama para gravar ----------
create or replace function public.ns_gravar(p jsonb)
returns text language plpgsql security definer set search_path = public as $$
declare
  cab  text := coalesce(current_setting('request.headers', true), '{}')::json ->> 'x-hub-robo';
  ok   text;
  op   text := p ->> 'operacao';
begin
  select codigo into ok from public.ns_robo where id = 1;
  if cab is null or ok is null or cab <> ok then
    raise exception 'código do robô inválido' using errcode = '42501';
  end if;

  -- Só registro de execução (sem e-mail)
  if p ? 'execucao' then
    insert into public.ns_execucoes (resumo) values (left(p ->> 'execucao', 2000));
    return 'ok';
  end if;

  if op not in ('araraquara','nordeste-paulista','jaboticabal','centro-rondonia',
                'limeira','jundiai','salto-itu','oeste-saude') then
    raise exception 'operação desconhecida: %', op;
  end if;

  insert into public.ns_consolidados (operacao, data_email, periodo, dados, gravado_em)
  values (op, (p ->> 'data_email')::date, coalesce(p ->> 'periodo', ''), p -> 'dados', now())
  on conflict (operacao, data_email)
  do update set periodo = excluded.periodo, dados = excluded.dados, gravado_em = now();
  return 'ok';
end $$;

revoke all on function public.ns_gravar(jsonb) from public;
grant execute on function public.ns_gravar(jsonb) to anon, authenticated;

-- ---------- 5. Mostra o código do robô (copie e guarde nas configurações do Claude) ----------
select codigo as "CÓDIGO DO ROBÔ (copie)" from public.ns_robo;
