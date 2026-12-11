-- =====================================================================
-- Mapa da sala 07: equipes
-- Rodar uma vez no Supabase: SQL Editor > New query > colar tudo > Run.
-- Pode ser rodado de novo sem estragar nada.
-- =====================================================================

create table if not exists public.sala07_equipes (
  id   bigint generated always as identity primary key,
  nome text not null unique,
  cor  text not null default '#64748b'
);
alter table public.sala07_equipes enable row level security;

drop policy if exists "usar equipes sala 07" on public.sala07_equipes;
create policy "usar equipes sala 07" on public.sala07_equipes
  for all to authenticated
  using (public.tem_acesso('mapa-sala-07'))
  with check (public.tem_acesso('mapa-sala-07'));

grant select, insert, update, delete on public.sala07_equipes to authenticated;

-- Cada PA pode ter uma equipe. Se a equipe for apagada, a PA fica sem equipe.
alter table public.sala07_posicoes
  add column if not exists equipe_id bigint references public.sala07_equipes(id) on delete set null;

-- Histórico passa a registrar também a troca de equipe.
create or replace function public.sala07_ao_alterar()
returns trigger language plpgsql security definer set search_path = public as $$
declare eq_antes text; eq_depois text;
begin
  new.atualizado_em := now();
  new.atualizado_por := coalesce(auth.jwt() ->> 'email', 'sistema');
  if new.ocupante is distinct from old.ocupante then
    insert into public.sala07_historico (posicao, antes, depois, por)
    values (new.id, old.ocupante, new.ocupante, new.atualizado_por);
  end if;
  if new.equipe_id is distinct from old.equipe_id then
    select nome into eq_antes  from public.sala07_equipes where id = old.equipe_id;
    select nome into eq_depois from public.sala07_equipes where id = new.equipe_id;
    insert into public.sala07_historico (posicao, antes, depois, por)
    values (new.id, 'Equipe: ' || coalesce(eq_antes, 'sem equipe'),
                    'Equipe: ' || coalesce(eq_depois, 'sem equipe'), new.atualizado_por);
  end if;
  return new;
end;
$$;
