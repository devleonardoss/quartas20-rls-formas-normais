import { createClient, type Session, type SupabaseClient } from '@supabase/supabase-js'

export interface Perfil {
  id: string
  nome: string
  role: string
  loja_id: string
}

export const SENHA_LAB = 'SenhaLab123!'

// Estado único do app (SPA: um navegador = um usuário, então variável de módulo basta).
let client: SupabaseClient | null = null
const session = ref<Session | null>(null)
const pronto = ref(false) // sessão inicial já foi lida do localStorage
const perfis = reactive<{ inseguro: Perfil | null; seguro: Perfil | null }>({ inseguro: null, seguro: null })
const toast = ref<{ msg: string; tipo: 'ok' | 'erro' } | null>(null)
let toastTimer: ReturnType<typeof setTimeout> | undefined

export function useSupabase() {
  const cfg = useRuntimeConfig().public
  const url = String(cfg.supabaseUrl || '')
  const anonKey = String(cfg.supabaseAnonKey || '')
  const configurado = !!(url && anonKey)

  if (configurado && !client) {
    client = createClient(url, anonKey)
    client.auth.getSession().then(({ data }) => {
      session.value = data.session
      carregarPerfis().finally(() => (pronto.value = true))
    })
    client.auth.onAuthStateChange((_evento, s) => {
      const trocouUsuario = s?.user.id !== session.value?.user.id
      session.value = s
      if (trocouUsuario) carregarPerfis()
    })
  }

  // Lê o próprio perfil nas duas tabelas (o RLS só devolve a linha do usuário logado).
  async function carregarPerfis() {
    if (!client || !session.value) {
      perfis.inseguro = perfis.seguro = null
      return
    }
    const [a, b] = await Promise.all([
      client.from('perfis_inseguro').select('*').maybeSingle(),
      client.from('perfis_seguro').select('*').maybeSingle(),
    ])
    perfis.inseguro = a.data
    perfis.seguro = b.data
  }

  // Login 1 clique: tenta entrar; se a conta não existir, cria e já entra.
  // O Supabase responde "Invalid login credentials" tanto para conta inexistente
  // quanto para senha errada, então qualquer falha de login tenta o signUp.
  async function entrar(email: string, senha = SENHA_LAB) {
    if (!client) return
    const login = await client.auth.signInWithPassword({ email, password: senha })
    if (login.error) {
      const cadastro = await client.auth.signUp({ email, password: senha })
      if (cadastro.error) throw cadastro.error
      if (!cadastro.data.session) {
        throw new Error('Conta criada, mas sem sessão: desative "Confirm email" em Authentication → Providers → Email.')
      }
      session.value = cadastro.data.session
    } else {
      session.value = login.data.session
    }
    await carregarPerfis()
  }

  async function sair() {
    await client?.auth.signOut()
    session.value = null
    await carregarPerfis()
  }

  function notificar(msg: string, tipo: 'ok' | 'erro' = 'ok') {
    toast.value = { msg, tipo }
    clearTimeout(toastTimer)
    toastTimer = setTimeout(() => (toast.value = null), 4000)
  }

  return {
    // Os componentes só são montados quando `configurado` é true (ver app.vue).
    supabase: client as SupabaseClient,
    configurado,
    url,
    anonKey,
    session,
    pronto,
    perfis,
    toast,
    carregarPerfis,
    entrar,
    sair,
    notificar,
  }
}
