<script setup lang="ts">
import { SENHA_LAB } from '~/composables/useSupabase'

const { entrar, notificar } = useSupabase()
const email = ref('loja_a@teste.com')
const senha = ref(SENHA_LAB)
const carregando = ref(false)

const demos = [
  { email: 'loja_a@teste.com', loja: 'TechStore Alpha', sigla: 'TA' },
  { email: 'loja_b@teste.com', loja: 'MegaShop Beta', sigla: 'MB' },
]

async function enviar(e?: string) {
  if (e) {
    email.value = e
    senha.value = SENHA_LAB
  }
  carregando.value = true
  try {
    await entrar(email.value, senha.value)
  } catch (err: any) {
    notificar(err.message, 'erro')
  } finally {
    carregando.value = false
  }
}
</script>

<template>
  <div class="grid min-h-screen lg:grid-cols-2">
    <!-- Lado da marca -->
    <div class="relative hidden overflow-hidden border-r border-zinc-800 bg-zinc-900 lg:flex lg:flex-col lg:justify-between lg:p-12">
      <div class="pointer-events-none absolute -left-32 -top-32 h-96 w-96 rounded-full bg-emerald-500/10 blur-3xl" />
      <div class="pointer-events-none absolute -bottom-40 right-0 h-96 w-96 rounded-full bg-indigo-500/10 blur-3xl" />
      <div class="relative flex items-center gap-2 font-semibold">
        <span class="grid h-8 w-8 place-items-center rounded-lg bg-zinc-100 text-zinc-900"><Icone nome="loja" /></span>
        Lojista<span class="text-zinc-500">.app</span>
      </div>
      <div class="relative max-w-md">
        <h1 class="text-3xl font-semibold leading-tight tracking-tight">Gestão de pedidos, clientes e faturamento da sua loja.</h1>
        <p class="mt-4 text-zinc-400">
          Um sistema de verdade, rodando sobre <b class="text-zinc-200">100 mil pedidos</b>, para você ver na prática o que muda quando o banco
          é feito do <span class="text-red-400">jeito vibe-code</span> ou do <span class="text-emerald-400">jeito profissional</span>.
        </p>
      </div>
      <p class="relative text-xs text-zinc-500">Laboratório de Engenharia de Dados · Supabase + PostgreSQL</p>
    </div>

    <!-- Formulário -->
    <div class="flex items-center justify-center p-6">
      <div class="w-full max-w-sm">
        <h2 class="text-2xl font-semibold tracking-tight">Entrar</h2>
        <p class="mt-1 text-sm text-zinc-400">Use uma conta de demonstração ou digite seus dados.</p>

        <div class="mt-6 grid gap-2">
          <button
            v-for="d in demos" :key="d.email" :disabled="carregando"
            class="flex items-center gap-3 rounded-xl border border-zinc-800 bg-zinc-900 p-3 text-left transition hover:border-zinc-600 disabled:opacity-50"
            @click="enviar(d.email)"
          >
            <span class="grid h-10 w-10 place-items-center rounded-lg bg-zinc-800 text-sm font-semibold">{{ d.sigla }}</span>
            <span class="flex-1">
              <span class="block text-sm font-medium">{{ d.loja }}</span>
              <span class="block text-xs text-zinc-500">{{ d.email }}</span>
            </span>
            <span class="text-xs text-zinc-500">Entrar →</span>
          </button>
        </div>

        <div class="my-6 flex items-center gap-3 text-xs text-zinc-600">
          <span class="h-px flex-1 bg-zinc-800" /> ou <span class="h-px flex-1 bg-zinc-800" />
        </div>

        <form class="space-y-3" @submit.prevent="enviar()">
          <label class="block">
            <span class="mb-1 block text-xs font-medium text-zinc-400">E-mail</span>
            <input v-model="email" type="email" required class="campo w-full" autocomplete="email" />
          </label>
          <label class="block">
            <span class="mb-1 block text-xs font-medium text-zinc-400">Senha</span>
            <input v-model="senha" type="password" required class="campo w-full" autocomplete="current-password" />
          </label>
          <button type="submit" class="btn-primario w-full" :disabled="carregando">{{ carregando ? 'Entrando…' : 'Entrar' }}</button>
        </form>
        <p class="mt-4 text-xs text-zinc-500">
          Se a conta não existir, ela é criada automaticamente. E-mails com <code>loja_b</code> entram na MegaShop Beta.
        </p>
      </div>
    </div>
  </div>
</template>
