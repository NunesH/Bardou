// Conexão com o Supabase (Project Settings > API).
// Use a chave PÚBLICA: "publishable" (sb_publishable_...) ou "anon" (eyJ...).
// Ela pode ficar visível: quem protege os dados é o login + as regras do banco (supabase-setup.sql).
// NUNCA coloque aqui a chave "secret" / "service_role".
// Enquanto estiver vazio, o painel abre em modo demonstração (dados só neste navegador).
window.CQ_CONFIG = {
  url: 'https://jwrdlrphnxngtfcznwkm.supabase.co',   // ex.: 'https://abcdefgh.supabase.co'
  key: 'sb_publishable_eqaqSBSOQgoWrJ-V105mdQ_Q-gU9SAH'    // ex.: 'sb_publishable_xxxxxxxxxxxxxxxx'
};
