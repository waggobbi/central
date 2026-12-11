-- =====================================================================
-- Meu Dia: campo de detalhes nas tarefas (como executar, anotações)
-- Rodar uma vez no Supabase: SQL Editor > New query > colar tudo > Run.
-- Pode ser rodado de novo sem estragar nada. Não apaga nenhum dado.
-- (As tarefas delegadas usam o campo "obs", que já existe.)
-- =====================================================================
alter table public.md_tarefas add column if not exists detalhes text not null default '';
