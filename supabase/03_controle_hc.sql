-- =====================================================================
-- Controle de HC (headcount) das operações
-- Rodar uma vez no Supabase: SQL Editor > New query > colar tudo > Run.
-- Pode ser rodado de novo sem estragar nada.
-- Precisa que o script 01 já tenha sido rodado (tabela acessos e tem_acesso).
-- =====================================================================

-- ---------- 1. Operações (cada uma com o HC contratado) ----------
create table if not exists public.hc_operacoes (
  id             bigint generated always as identity primary key,
  nome           text not null unique,
  contrato       int  not null default 0 check (contrato >= 0),
  ordem          int  not null default 999,
  atualizado_em  timestamptz not null default now(),
  atualizado_por text
);
alter table public.hc_operacoes enable row level security;

drop policy if exists "usar operações hc" on public.hc_operacoes;
create policy "usar operações hc" on public.hc_operacoes
  for all to authenticated
  using (public.tem_acesso('controle-hc'))
  with check (public.tem_acesso('controle-hc'));

-- ---------- 2. Pessoas e vagas de cada operação ----------
-- vaga = true: vaga em aberto (não conta no HC atual).
-- aberta_rh = true: a vaga já foi aberta no RH / sistema.
create table if not exists public.hc_pessoas (
  id             bigint generated always as identity primary key,
  operacao_id    bigint not null references public.hc_operacoes(id) on delete cascade,
  nome           text not null,
  obs            text not null default '',
  vaga           boolean not null default false,
  aberta_rh      boolean not null default false,
  atualizado_em  timestamptz not null default now(),
  atualizado_por text
);
alter table public.hc_pessoas enable row level security;

drop policy if exists "usar pessoas hc" on public.hc_pessoas;
create policy "usar pessoas hc" on public.hc_pessoas
  for all to authenticated
  using (public.tem_acesso('controle-hc'))
  with check (public.tem_acesso('controle-hc'));

-- ---------- 3. Histórico (quem mudou o quê e quando) ----------
create table if not exists public.hc_historico (
  id        bigint generated always as identity primary key,
  operacao  text,
  descricao text not null,
  por       text,
  em        timestamptz not null default now()
);
alter table public.hc_historico enable row level security;

drop policy if exists "ver histórico hc" on public.hc_historico;
create policy "ver histórico hc" on public.hc_historico
  for select to authenticated using (public.tem_acesso('controle-hc'));

grant select, insert, update, delete on public.hc_operacoes to authenticated;
grant select, insert, update, delete on public.hc_pessoas to authenticated;
grant select on public.hc_historico to authenticated;

-- ---------- 4. Dados de hoje, copiados do Controle de HCs (HTML) ----------
-- Só entram se as tabelas ainda estiverem vazias.
insert into public.hc_operacoes (nome, contrato, ordem)
select * from (values
  ('JUNDIAÍ', 15, 1),
  ('SALTO / ITU', 12, 2),
  ('LIMEIRA', 7, 3),
  ('CENTRO RONDÔNIA', 7, 4),
  ('NORDESTE / JABOTI', 6, 5),
  ('ARARAQUARA SAC', 10, 6),
  ('ARARAQUARA AG', 4, 7),
  ('ARARAQUARA BKO', 4, 8),
  ('OESTE SAÚDE', 1, 9)
) as v(nome, contrato, ordem)
where not exists (select 1 from public.hc_operacoes);

insert into public.hc_pessoas (operacao_id, nome, obs, vaga, aberta_rh)
select o.id, v.nome, v.obs, v.vaga, v.aberta_rh
from (values
    (1, 'JUNDIAÍ', 'AMANDA ANDRADE LOPES', '', false, false),
    (2, 'JUNDIAÍ', 'CAMILLA NASCIMENTO', '', false, false),
    (3, 'JUNDIAÍ', 'GILVAN MANOEL CASTRO MELO', 'MADRUGADA', false, false),
    (4, 'JUNDIAÍ', 'GIOVANNA MARTINS CAMARA', 'CANAL DIGITAL', false, false),
    (5, 'JUNDIAÍ', 'HENRIQUE GRANDEL', '', false, false),
    (6, 'JUNDIAÍ', 'IRYS DE SOUZA MEIRELES', '', false, false),
    (7, 'JUNDIAÍ', 'ISABELLE MARIANO', '', false, false),
    (8, 'JUNDIAÍ', 'KAMILA SCHIMANESKI MARCONDES', '', false, false),
    (9, 'JUNDIAÍ', 'LETICIA RODRIGUES MARQUES', '', false, false),
    (10, 'JUNDIAÍ', 'LILIANE GOMES DA GOSTA', '', false, false),
    (11, 'JUNDIAÍ', 'LUANA BERNARDES PEIXOTO', '', false, false),
    (12, 'JUNDIAÍ', 'MARIA ALEXANDRE', '', false, false),
    (13, 'JUNDIAÍ', 'PATRICIA GONÇALVES', 'TREINAMENTO', false, false),
    (14, 'JUNDIAÍ', 'VICTOR GABRIEL DA SILVA ALVES', '', false, false),
    (15, 'JUNDIAÍ', 'YASMIN SCOPINHO', '', false, false),
    (16, 'SALTO / ITU', 'AMANDA GABRIELLE DE LIMA VALLERIO', '', false, false),
    (17, 'SALTO / ITU', 'ANA BEATRIZ CALLEGARI', '', false, false),
    (18, 'SALTO / ITU', 'BRUNA MADEU REBELLO', '', false, false),
    (19, 'SALTO / ITU', 'CINARA LOBRIGATE', '', false, false),
    (20, 'SALTO / ITU', 'GABRIEL GUARNIERI', '', false, false),
    (21, 'SALTO / ITU', 'JOYCE PINTO DOS SANTOS', '', false, false),
    (22, 'SALTO / ITU', 'MICAELLE DA SILVA FREITAS', '', false, false),
    (23, 'SALTO / ITU', 'MICAELY AUGUSTO GOMES DA COSTA', '', false, false),
    (24, 'SALTO / ITU', 'RAFAELA CRISTINA FERRARI', '', false, false),
    (25, 'SALTO / ITU', 'RUTH CRISTINA SILVA', '', false, false),
    (26, 'SALTO / ITU', 'THAUANA CAROLINA DE CAMARGO', '', false, false),
    (27, 'SALTO / ITU', 'ABERTO 10:30 - 18:42', '', true, false),
    (28, 'LIMEIRA', 'ANA CAROLINA PEDROSO BISPO', 'HORISTA', false, false),
    (29, 'LIMEIRA', 'ESTEFANI BARBOSA DA SILVA', '', false, false),
    (30, 'LIMEIRA', 'GABRIELA ROSA DA SILVA', '', false, false),
    (31, 'LIMEIRA', 'JUNIELY MILENA SANTOS GAMA', '', false, false),
    (32, 'LIMEIRA', 'MICHELY VASCONCELOS', '', false, false),
    (33, 'LIMEIRA', 'THAIS VERÍSSIMO', '', false, false),
    (34, 'LIMEIRA', 'KELEN CARDOSO', '', false, false),
    (35, 'CENTRO RONDÔNIA', 'BRENDA MARQUES', '', false, false),
    (36, 'CENTRO RONDÔNIA', 'DANIELE ALVES LEITE', '', false, false),
    (37, 'CENTRO RONDÔNIA', 'HIDIA NARA SOARES ANDRADE', '', false, false),
    (38, 'CENTRO RONDÔNIA', 'LETICIA DE OLIVEIRA DA SILVA', '', false, false),
    (39, 'CENTRO RONDÔNIA', 'MARCILIA FERREIRA VIANA', '', false, false),
    (40, 'CENTRO RONDÔNIA', 'MICHELLE CRISTINA CRESPO', '', false, false),
    (41, 'CENTRO RONDÔNIA', 'DANIELA MIGUEL DE OLIVEIRA', 'NOVA', false, false),
    (42, 'CENTRO RONDÔNIA', 'HENRIQUE GRANDEL', 'HORISTA', false, false),
    (43, 'NORDESTE / JABOTI', 'GABRIEL HENRIQUE', 'HORISTA', false, false),
    (44, 'NORDESTE / JABOTI', 'GIOVANNA FRESCHI OLIVATO', '', false, false),
    (45, 'NORDESTE / JABOTI', 'LAIS DE JESUS', '', false, false),
    (46, 'NORDESTE / JABOTI', 'LUCIMARA BARBOSA DE SIQUEIRA', '', false, false),
    (47, 'NORDESTE / JABOTI', 'VITÓRIA ANTONELY DE SOUSA DIAS', '', false, false),
    (48, 'NORDESTE / JABOTI', 'JAQUELINE ALVES DE SOUZA', '', false, false),
    (49, 'NORDESTE / JABOTI', 'ABERTO 09H - MONICA LOPES', '', true, false),
    (50, 'ARARAQUARA SAC', 'ABERTO - 11:30 - THALITA CAMACHO', '', true, false),
    (51, 'ARARAQUARA SAC', 'GUSTAVO OLIVEIRA', '', false, false),
    (52, 'ARARAQUARA SAC', 'JANARA MARIA', '', false, false),
    (53, 'ARARAQUARA SAC', 'JENNIFER BARCELOS', '', false, false),
    (54, 'ARARAQUARA SAC', 'LETICIA TONIOLLO', '', false, false),
    (55, 'ARARAQUARA SAC', 'MALU MERCIA', '', false, false),
    (56, 'ARARAQUARA SAC', 'MAYARA JANE', '', false, false),
    (57, 'ARARAQUARA SAC', 'TATIANA APARECIDA', '', false, false),
    (58, 'ARARAQUARA SAC', 'VALENTINA BELO', '', false, false),
    (59, 'ARARAQUARA SAC', 'VIVIANE BERÇACOLA', '', false, false),
    (60, 'ARARAQUARA AG', 'DIOGO AUGUSTO', '', false, false),
    (61, 'ARARAQUARA AG', 'ISABELLE BUZO', '', false, false),
    (62, 'ARARAQUARA AG', 'JENNIFER CAMPOMIZZO', '', false, false),
    (63, 'ARARAQUARA AG', 'LUANA KAREN', '', false, false),
    (64, 'ARARAQUARA BKO', 'ANA MAIA', '', false, false),
    (65, 'ARARAQUARA BKO', 'RAFAELE LA RATA', '', false, false),
    (66, 'ARARAQUARA BKO', 'SARAH CRISTINA', '', false, false),
    (67, 'ARARAQUARA BKO', 'THAINA SHARON', '', false, false),
    (68, 'OESTE SAÚDE', 'SARAH HORISTA', '', false, false)
) as v(n, operacao, nome, obs, vaga, aberta_rh)
join public.hc_operacoes o on o.nome = v.operacao
where not exists (select 1 from public.hc_pessoas)
order by v.n;

-- ---------- 5. Toda alteração grava data, autor e uma linha no histórico ----------
create or replace function public.hc_operacoes_ao_alterar()
returns trigger language plpgsql security definer set search_path = public as $$
declare quem text := coalesce(auth.jwt() ->> 'email', 'sistema');
begin
  if tg_op = 'INSERT' then
    new.atualizado_em := now(); new.atualizado_por := quem;
    insert into hc_historico (operacao, descricao, por)
    values (new.nome, 'Operação criada (contrato ' || new.contrato || ')', quem);
    return new;
  elsif tg_op = 'UPDATE' then
    new.atualizado_em := now(); new.atualizado_por := quem;
    if new.nome is distinct from old.nome then
      insert into hc_historico (operacao, descricao, por)
      values (new.nome, 'Nome alterado: ' || old.nome || ' → ' || new.nome, quem);
    end if;
    if new.contrato is distinct from old.contrato then
      insert into hc_historico (operacao, descricao, por)
      values (new.nome, 'Contrato: ' || old.contrato || ' → ' || new.contrato, quem);
    end if;
    return new;
  else
    insert into hc_historico (operacao, descricao, por)
    values (old.nome, 'Operação excluída', quem);
    return old;
  end if;
end;
$$;

create or replace function public.hc_pessoas_ao_alterar()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  quem text := coalesce(auth.jwt() ->> 'email', 'sistema');
  op_nome text;
  op_antes text;
  partes text[] := '{}';
begin
  if tg_op = 'DELETE' then
    select nome into op_nome from hc_operacoes where id = old.operacao_id;
    -- Se a operação inteira foi excluída, o histórico já registrou isso.
    if op_nome is not null then
      insert into hc_historico (operacao, descricao, por)
      values (op_nome, case when old.vaga then 'Vaga removida: ' else 'Colaborador removido: ' end || old.nome, quem);
    end if;
    return old;
  end if;

  new.atualizado_em := now(); new.atualizado_por := quem;
  select nome into op_nome from hc_operacoes where id = new.operacao_id;

  if tg_op = 'INSERT' then
    insert into hc_historico (operacao, descricao, por)
    values (op_nome, case when new.vaga then 'Vaga lançada: ' else 'Colaborador adicionado: ' end || new.nome, quem);
    return new;
  end if;

  -- UPDATE
  if old.vaga and not new.vaga then
    partes := partes || ('Vaga "' || old.nome || '" preenchida por ' || new.nome);
  elsif not old.vaga and new.vaga then
    partes := partes || (old.nome || ' virou vaga em aberto (' || new.nome || ')');
  elsif new.nome is distinct from old.nome then
    partes := partes || ('Nome: ' || old.nome || ' → ' || new.nome);
  end if;
  if new.vaga and old.vaga and new.aberta_rh is distinct from old.aberta_rh then
    partes := partes || (case when new.aberta_rh then 'Vaga "' || new.nome || '" marcada como aberta no RH'
                              else 'Vaga "' || new.nome || '" voltou para pendente de abertura' end);
  end if;
  if new.obs is distinct from old.obs then
    partes := partes || (new.nome || ': obs ' || coalesce(nullif(old.obs, ''), '(vazio)') || ' → ' || coalesce(nullif(new.obs, ''), '(vazio)'));
  end if;
  if new.operacao_id is distinct from old.operacao_id then
    select nome into op_antes from hc_operacoes where id = old.operacao_id;
    partes := partes || (new.nome || ' mudou de ' || coalesce(op_antes, '?') || ' para ' || op_nome);
  end if;
  if array_length(partes, 1) > 0 then
    insert into hc_historico (operacao, descricao, por)
    values (op_nome, array_to_string(partes, '; '), quem);
  end if;
  return new;
end;
$$;

drop trigger if exists hc_operacoes_ao_alterar on public.hc_operacoes;
create trigger hc_operacoes_ao_alterar
  before insert or update or delete on public.hc_operacoes
  for each row execute function public.hc_operacoes_ao_alterar();

drop trigger if exists hc_pessoas_ao_alterar on public.hc_pessoas;
create trigger hc_pessoas_ao_alterar
  before insert or update or delete on public.hc_pessoas
  for each row execute function public.hc_pessoas_ao_alterar();
