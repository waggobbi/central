-- =====================================================================
-- Meu Dia (página inicial): notas, tarefas, delegadas, lembretes, atalhos
-- Rodar uma vez no Supabase: SQL Editor > New query > colar tudo > Run.
-- Pode ser rodado de novo sem estragar nada.
-- Cada usuário vê e mexe SOMENTE nos próprios dados.
-- =====================================================================

-- ---------- 1. Bloco de notas (um por usuário) ----------
create table if not exists public.md_notas (
  user_id       uuid primary key default auth.uid() references auth.users(id) on delete cascade,
  texto         text not null default '',
  atualizado_em timestamptz not null default now()
);

-- ---------- 2. Checklist de tarefas ----------
-- prioridade = true: aparece em "Prioridades do dia" (no máximo 3, controlado na tela).
-- Tarefa não feita continua aparecendo nos dias seguintes.
create table if not exists public.md_tarefas (
  id         bigint generated always as identity primary key,
  user_id    uuid not null default auth.uid() references auth.users(id) on delete cascade,
  titulo     text not null,
  prazo      date,
  prioridade boolean not null default false,
  feito      boolean not null default false,
  feito_em   timestamptz,
  criado_em  timestamptz not null default now()
);

-- ---------- 3. Tarefas delegadas ----------
create table if not exists public.md_delegadas (
  id           bigint generated always as identity primary key,
  user_id      uuid not null default auth.uid() references auth.users(id) on delete cascade,
  titulo       text not null,
  pessoa       text not null,
  prazo        date,
  status       text not null default 'pendente' check (status in ('pendente','andamento','feito')),
  obs          text not null default '',
  concluido_em timestamptz,
  criado_em    timestamptz not null default now()
);

-- ---------- 4. Lembretes com data ----------
create table if not exists public.md_lembretes (
  id        bigint generated always as identity primary key,
  user_id   uuid not null default auth.uid() references auth.users(id) on delete cascade,
  texto     text not null,
  data      date not null,
  feito     boolean not null default false,
  criado_em timestamptz not null default now()
);

-- ---------- 5. Atalhos rápidos (links) ----------
create table if not exists public.md_atalhos (
  id        bigint generated always as identity primary key,
  user_id   uuid not null default auth.uid() references auth.users(id) on delete cascade,
  nome      text not null,
  url       text not null check (url ~* '^https?://'),
  ordem     int not null default 999,
  criado_em timestamptz not null default now()
);

-- ---------- Regras: cada um só vê o que é seu ----------
do $$
declare t text;
begin
  foreach t in array array['md_notas','md_tarefas','md_delegadas','md_lembretes','md_atalhos'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('drop policy if exists "só o dono" on public.%I', t);
    execute format('create policy "só o dono" on public.%I for all to authenticated
                    using (user_id = auth.uid()) with check (user_id = auth.uid())', t);
    execute format('grant select, insert, update, delete on public.%I to authenticated', t);
  end loop;
end $$;

create index if not exists md_tarefas_user   on public.md_tarefas (user_id, feito);
create index if not exists md_delegadas_user on public.md_delegadas (user_id, status);
create index if not exists md_lembretes_user on public.md_lembretes (user_id, feito, data);
