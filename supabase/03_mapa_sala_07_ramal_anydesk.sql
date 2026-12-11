-- =====================================================================
-- Mapa da sala 07: Ramal e AnyDesk de cada PA
-- Rodar uma vez no Supabase: SQL Editor > New query > colar tudo > Run.
-- Pode ser rodado de novo sem estragar nada.
-- =====================================================================

alter table public.sala07_posicoes add column if not exists ramal   text;
alter table public.sala07_posicoes add column if not exists anydesk text;

-- Histórico passa a registrar também mudança de Ramal e AnyDesk.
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
  if new.ramal is distinct from old.ramal then
    insert into public.sala07_historico (posicao, antes, depois, por)
    values (new.id, 'Ramal: ' || coalesce(old.ramal, '-'), 'Ramal: ' || coalesce(new.ramal, '-'), new.atualizado_por);
  end if;
  if new.anydesk is distinct from old.anydesk then
    insert into public.sala07_historico (posicao, antes, depois, por)
    values (new.id, 'AnyDesk: ' || coalesce(old.anydesk, '-'), 'AnyDesk: ' || coalesce(new.anydesk, '-'), new.atualizado_por);
  end if;
  return new;
end;
$$;
