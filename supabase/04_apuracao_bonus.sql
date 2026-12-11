-- =====================================================================
-- Apuração de Bônus (atendentes e supervisores)
-- Rodar uma vez no Supabase: SQL Editor > New query > colar tudo > Run.
-- Pode ser rodado de novo sem estragar nada.
-- Precisa que o script 01 já tenha sido rodado (tabela acessos e tem_acesso).
-- =====================================================================

-- ---------- 1. Regras e cadastros que valem para todos os meses ----------
-- Valores do bônus, vínculos de nomes 360 x ponto, nomes sociais, carteiras digitais,
-- metas de NS e supervisores de cada operação. Fica tudo numa linha só (id = 1).
create table if not exists public.bonus_config (
  id             int primary key default 1 check (id = 1),
  dados          jsonb not null default '{}'::jsonb,
  atualizado_em  timestamptz not null default now(),
  atualizado_por text
);
alter table public.bonus_config enable row level security;

drop policy if exists "usar regras do bônus" on public.bonus_config;
create policy "usar regras do bônus" on public.bonus_config
  for all to authenticated
  using (public.tem_acesso('apuracao-bonus'))
  with check (public.tem_acesso('apuracao-bonus'));

-- ---------- 2. Apuração de cada mês ----------
-- mes = '2026-11'. dados = relatórios importados e tudo o que foi lançado.
-- fechado = true: o mês não pode mais ser alterado (só reabrindo).
create table if not exists public.bonus_meses (
  mes            text primary key check (mes ~ '^\d{4}-\d{2}$'),
  dados          jsonb not null default '{}'::jsonb,
  fechado        boolean not null default false,
  atualizado_em  timestamptz not null default now(),
  atualizado_por text
);
alter table public.bonus_meses enable row level security;

drop policy if exists "usar meses do bônus" on public.bonus_meses;
create policy "usar meses do bônus" on public.bonus_meses
  for all to authenticated
  using (public.tem_acesso('apuracao-bonus'))
  with check (public.tem_acesso('apuracao-bonus'));

-- ---------- 3. Histórico (fechamentos e reaberturas) ----------
create table if not exists public.bonus_historico (
  id        bigint generated always as identity primary key,
  mes       text,
  descricao text not null,
  por       text,
  em        timestamptz not null default now()
);
alter table public.bonus_historico enable row level security;

drop policy if exists "ver histórico do bônus" on public.bonus_historico;
create policy "ver histórico do bônus" on public.bonus_historico
  for select to authenticated using (public.tem_acesso('apuracao-bonus'));

-- ---------- 4. Quem alterou, trava do mês fechado e histórico ----------
create or replace function public.bonus_ao_gravar()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  new.atualizado_em := now();
  new.atualizado_por := coalesce(auth.jwt() ->> 'email', 'sistema');
  if tg_table_name = 'bonus_meses' then
    if tg_op = 'UPDATE' and old.fechado and new.fechado then
      raise exception 'O mês % está fechado. Reabra o mês para alterar.', old.mes;
    end if;
    if tg_op = 'UPDATE' and old.fechado is distinct from new.fechado then
      insert into public.bonus_historico (mes, descricao, por)
      values (new.mes, case when new.fechado then 'Mês fechado' else 'Mês reaberto' end, new.atualizado_por);
    elsif tg_op = 'INSERT' and new.fechado then
      insert into public.bonus_historico (mes, descricao, por) values (new.mes, 'Mês fechado', new.atualizado_por);
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists bonus_config_gravar on public.bonus_config;
create trigger bonus_config_gravar before insert or update on public.bonus_config
  for each row execute function public.bonus_ao_gravar();

drop trigger if exists bonus_meses_gravar on public.bonus_meses;
create trigger bonus_meses_gravar before insert or update on public.bonus_meses
  for each row execute function public.bonus_ao_gravar();

-- Mês fechado também não pode ser apagado.
create or replace function public.bonus_ao_apagar()
returns trigger language plpgsql as $$
begin
  if old.fechado then raise exception 'O mês % está fechado e não pode ser apagado.', old.mes; end if;
  return old;
end;
$$;
drop trigger if exists bonus_meses_apagar on public.bonus_meses;
create trigger bonus_meses_apagar before delete on public.bonus_meses
  for each row execute function public.bonus_ao_apagar();

grant select, insert, update, delete on public.bonus_config to authenticated;
grant select, insert, update, delete on public.bonus_meses to authenticated;
grant select on public.bonus_historico to authenticated;
