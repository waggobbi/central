-- =====================================================================
-- Central Operacional: controle de acesso por ferramenta + Mapa da sala 07
-- Rodar uma vez no Supabase: SQL Editor > New query > colar tudo > Run.
-- Pode ser rodado de novo sem estragar nada.
-- =====================================================================

-- ---------- 1. Quem pode usar qual ferramenta ----------
-- Cada linha libera uma ferramenta para um usuário.
-- ferramenta = '*' libera todas (usado para o administrador).
create table if not exists public.acessos (
  user_id    uuid not null references auth.users(id) on delete cascade,
  ferramenta text not null,
  primary key (user_id, ferramenta)
);
alter table public.acessos enable row level security;

drop policy if exists "ver os próprios acessos" on public.acessos;
create policy "ver os próprios acessos" on public.acessos
  for select to authenticated using (user_id = auth.uid());

-- Função usada pelas regras de segurança das ferramentas.
create or replace function public.tem_acesso(f text)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.acessos
    where user_id = auth.uid() and (ferramenta = f or ferramenta = '*')
  );
$$;

-- Hoje só existe o usuário do Wag: ele recebe acesso a todas as ferramentas.
insert into public.acessos (user_id, ferramenta)
select id, '*' from auth.users
on conflict do nothing;

-- ---------- 2. Mapa da sala 07 ----------
create table if not exists public.sala07_posicoes (
  id             text primary key,          -- número da PA ('203') ou supervisor ('S1')
  tipo           text not null default 'pa', -- 'pa' ou 'supervisor'
  ocupante       text not null default 'VAGO',
  atualizado_em  timestamptz not null default now(),
  atualizado_por text
);
alter table public.sala07_posicoes enable row level security;

drop policy if exists "ver mapa sala 07" on public.sala07_posicoes;
create policy "ver mapa sala 07" on public.sala07_posicoes
  for select to authenticated using (public.tem_acesso('mapa-sala-07'));

drop policy if exists "editar mapa sala 07" on public.sala07_posicoes;
create policy "editar mapa sala 07" on public.sala07_posicoes
  for update to authenticated
  using (public.tem_acesso('mapa-sala-07'))
  with check (public.tem_acesso('mapa-sala-07'));

create table if not exists public.sala07_historico (
  id       bigint generated always as identity primary key,
  posicao  text not null,
  antes    text,
  depois   text,
  por      text,
  em       timestamptz not null default now()
);
alter table public.sala07_historico enable row level security;

drop policy if exists "ver histórico sala 07" on public.sala07_historico;
create policy "ver histórico sala 07" on public.sala07_historico
  for select to authenticated using (public.tem_acesso('mapa-sala-07'));

-- Toda alteração grava data, autor e uma linha no histórico.
create or replace function public.sala07_ao_alterar()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  new.atualizado_em := now();
  new.atualizado_por := coalesce(auth.jwt() ->> 'email', 'sistema');
  if new.ocupante is distinct from old.ocupante then
    insert into public.sala07_historico (posicao, antes, depois, por)
    values (new.id, old.ocupante, new.ocupante, new.atualizado_por);
  end if;
  return new;
end;
$$;

drop trigger if exists sala07_ao_alterar on public.sala07_posicoes;
create trigger sala07_ao_alterar before update on public.sala07_posicoes
  for each row execute function public.sala07_ao_alterar();

-- Situação de hoje, copiada do Excel "MAPA SALA 7.xlsx".
insert into public.sala07_posicoes (id, tipo, ocupante) values
  ('203','pa','GUSTAVO'),('202','pa','VITORIA'),('201','pa','MAYARA'),('126','pa','VAGO'),
  ('127','pa','LETICIA'),('128','pa','DISPONÍVEL'),('129','pa','DISPONÍVEL'),('130','pa','VAGO'),
  ('131','pa','VAGO'),('132','pa','VAGO'),('133','pa','VAGO'),
  ('140','pa','VALENTINA'),('139','pa','JANARA'),('138','pa','DISPONÍVEL'),('137','pa','DISPONÍVEL'),
  ('136','pa','DISPONÍVEL'),('135','pa','VAGO'),('134','pa','VAGO'),
  ('143','pa','THAINÁ'),('144','pa','DISPONÍVEL'),('145','pa','SARAH'),('146','pa','VAGO'),
  ('147','pa','VAGO'),('148','pa','VAGO'),('149','pa','VAGO'),
  ('156','pa','VAGO'),('155','pa','RUTH'),('154','pa','CINARA'),('153','pa','AMANDA'),
  ('152','pa','MICAELLE'),('151','pa','DISPONÍVEL'),('150','pa','JOYCE'),
  ('159','pa','MARIA'),('160','pa','YASMIN'),('161','pa','LILIANE'),('162','pa','GIOVANNA'),
  ('163','pa','HENRIQUE'),('164','pa','GABRIEL'),('165','pa','MICAELY'),
  ('173','pa','VICTOR'),('172','pa','IRYS'),('171','pa','KAMILA'),('170','pa','AMANDA'),
  ('169','pa','DISPONÍVEL'),('168','pa','ISABELLE'),('167','pa','BRUNA'),('166','pa','RAFAELA'),
  ('174','pa','GABRIELA'),('175','pa','MILENA'),('176','pa','ESTEFANI'),('177','pa','VAGO'),
  ('178','pa','VAGO'),('179','pa','VAGO'),('180','pa','VAGO'),('181','pa','VAGO'),
  ('200','pa','GUILHERME'),('199','pa','MICHELY'),('198','pa','VAGO'),('189','pa','VAGO'),
  ('188','pa','VAGO'),('187','pa','VAGO'),('186','pa','VAGO'),('185','pa','VAGO'),
  ('184','pa','VAGO'),('183','pa','VAGO'),('182','pa','VAGO'),
  ('S1','supervisor','MONICA'),('S2','supervisor','THAYNA'),('S3','supervisor','MANUELA'),
  ('S4','supervisor','WAGNER'),('S5','supervisor','RENATA')
on conflict (id) do nothing;

-- Permissões básicas para usuários logados (as regras acima filtram o resto).
grant select on public.acessos to authenticated;
grant select, update on public.sala07_posicoes to authenticated;
grant select on public.sala07_historico to authenticated;
grant execute on function public.tem_acesso(text) to authenticated;
