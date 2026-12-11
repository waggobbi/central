// Configuração compartilhada por todas as páginas da central.
// A chave abaixo é a "publishable" do Supabase, feita para ficar pública.
const SUPABASE_URL = "https://tqxjviarizmmdxuectqr.supabase.co";
const SUPABASE_ANON_KEY = "sb_publishable_Fc9DnM2mfVCgVvEne6FVfw_ua4E22Lx";
const sb = supabase.createClient(SUPABASE_URL, SUPABASE_ANON_KEY);
