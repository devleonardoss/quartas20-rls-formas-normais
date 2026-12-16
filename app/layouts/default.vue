<script setup lang="ts">
import { NOMES_LOJA } from '~/composables/useLab'

const { supabase, session, perfis, entrar, sair, carregarPerfis, notificar } = useSupabase()
const { modo, log, painelAberto } = useLab()
const route = useRoute()

const perfil = computed(() => (modo.value === 'vibe' ? perfis.inseguro : perfis.seguro))
const loja = computed(() => perfis.seguro?.loja_id ?? 'loja_a')
const outraLoja = computed(() => (loja.value === 'loja_a' ? 'loja_b' : 'loja_a'))
const iniciais = computed(() => (perfil.value?.nome ?? session.value?.user.email ?? '?').slice(0, 2).toUpperCase())

const menu = computed(() => [
  { para: '/', rotulo: 'Visão geral', icone: 'dashboard' },
  { para: '/pedidos', rotulo: 'Pedidos', icone: 'pedidos' },
  { para: '/clientes', rotulo: 'Clientes', icone: 'clientes' },
  { para: '/produtos', rotulo: 'Produtos', icone: 'produtos' },
  { para: '/financeiro', rotulo: 'Financeiro', icone: 'financeiro', trancado: perfil.value?.role !== 'admin' },
])
const titulos: Record<string, string> = {
  '/': 'Visão geral', '/pedidos': 'Pedidos', '/clientes': 'Clientes', '/produtos': 'Produtos', '/financeiro': 'Financeiro', '/conta': 'Minha conta',
}
const abaPainel = ref<'desafios' | 'log'>('desafios')
const menuMobile = ref(false)
watch(() => route.path, () => (menuMobile.value = false))

const ocupado = ref(false)
async function trocarLoja() {
  ocupado.value = true
  try {
    await entrar(`${outraLoja.value}@teste.com`)
    notificar(`Agora você está na ${NOMES_LOJA[outraLoja.value]}`)
  } catch (e: any) {
    notificar(e.message, 'erro')
  } finally {
    ocupado.value = false
  }
}
async function resetar() {
  ocupado.value = true
  const { error } = await supabase.rpc('resetar_lab')
  ocupado.value = false
  if (error) return notificar(error.message, 'erro')
  await carregarPerfis()
  notificar('Laboratório resetado. Recarregue a tela para ver os dados originais.')
}
const hora = (d: Date) => d.toLocaleTimeString('pt-BR')
</script>

<template>
  <div class="flex h-screen overflow-hidden">
    <!-- ============ Sidebar ============ -->
    <aside
      class="fixed inset-y-0 left-0 z-40 flex w-64 flex-col border-r border-zinc-800 bg-zinc-950 transition-transform lg:static lg:translate-x-0"
      :class="menuMobile ? 'translate-x-0' : '-translate-x-full'"
    >
      <div class="flex h-14 items-center gap-2 border-b border-zinc-800 px-4">
        <span class="grid h-7 w-7 place-items-center rounded-md bg-zinc-100 text-zinc-900"><Icone nome="loja" :tamanho="14" /></span>
        <div class="min-w-0 leading-tight">
          <div class="truncate text-sm font-semibold">{{ NOMES_LOJA[loja] }}</div>
          <div class="text-[11px] text-zinc-500">Lojista.app</div>
        </div>
      </div>

      <nav class="flex-1 space-y-0.5 p-3">
        <div class="px-2 pb-2 pt-1 text-[11px] font-medium uppercase tracking-wider text-zinc-600">Loja</div>
        <NuxtLink
          v-for="item in menu" :key="item.para" :to="item.para"
          class="flex items-center gap-3 rounded-lg px-2.5 py-2 text-sm text-zinc-400 transition hover:bg-zinc-900 hover:text-zinc-100"
          exact-active-class="!bg-zinc-800/70 !text-zinc-100"
        >
          <Icone :nome="item.icone" />
          <span class="flex-1">{{ item.rotulo }}</span>
          <Icone v-if="item.trancado" nome="lock" :tamanho="12" class="text-zinc-600" />
        </NuxtLink>
        <div class="px-2 pb-2 pt-5 text-[11px] font-medium uppercase tracking-wider text-zinc-600">Configurações</div>
        <NuxtLink
          to="/conta"
          class="flex items-center gap-3 rounded-lg px-2.5 py-2 text-sm text-zinc-400 transition hover:bg-zinc-900 hover:text-zinc-100"
          exact-active-class="!bg-zinc-800/70 !text-zinc-100"
        >
          <Icone nome="conta" /> Minha conta
        </NuxtLink>
      </nav>

      <div class="border-t border-zinc-800 p-3">
        <div class="flex items-center gap-3 rounded-lg p-2">
          <span class="grid h-9 w-9 place-items-center rounded-full bg-gradient-to-br from-zinc-600 to-zinc-800 text-xs font-semibold">{{ iniciais }}</span>
          <div class="min-w-0 flex-1 leading-tight">
            <div class="truncate text-sm font-medium">{{ perfil?.nome ?? '—' }}</div>
            <div class="truncate text-xs text-zinc-500">{{ session?.user.email }}</div>
          </div>
          <span class="rounded px-1.5 py-0.5 text-[10px] font-semibold uppercase" :class="perfil?.role === 'admin' ? 'bg-amber-400/15 text-amber-300' : 'bg-zinc-800 text-zinc-400'">
            {{ perfil?.role ?? '—' }}
          </span>
        </div>
        <div class="mt-2 grid grid-cols-3 gap-1">
          <button class="btn-icone" :disabled="ocupado" :title="`Entrar na ${NOMES_LOJA[outraLoja]}`" @click="trocarLoja">
            <Icone nome="loja" :tamanho="14" /><span>Trocar</span>
          </button>
          <button class="btn-icone" :disabled="ocupado" title="Desfaz tudo o que as demonstrações alteraram" @click="resetar">
            <Icone nome="reset" :tamanho="14" /><span>Resetar</span>
          </button>
          <button class="btn-icone" @click="sair"><Icone nome="sair" :tamanho="14" /><span>Sair</span></button>
        </div>
      </div>
    </aside>
    <div v-if="menuMobile" class="fixed inset-0 z-30 bg-black/50 lg:hidden" @click="menuMobile = false" />

    <!-- ============ Conteúdo ============ -->
    <div class="flex min-w-0 flex-1 flex-col">
      <header class="flex h-14 shrink-0 items-center gap-3 border-b border-zinc-800 bg-zinc-950/80 px-4 backdrop-blur">
        <button class="rounded-md p-1.5 text-zinc-400 hover:bg-zinc-900 lg:hidden" aria-label="Abrir menu" @click="menuMobile = true">
          <Icone nome="menu" />
        </button>
        <h1 class="text-sm font-medium">{{ titulos[route.path] ?? '' }}</h1>

        <div class="ml-auto flex items-center gap-2">
          <!-- O coração do lab: o mesmo sistema, dois bancos -->
          <div class="flex items-center rounded-lg border border-zinc-800 bg-zinc-900 p-0.5 text-xs" role="radiogroup" aria-label="Banco de dados em uso">
            <span class="hidden px-2 text-zinc-500 md:inline"><Icone nome="banco" :tamanho="12" class="inline" /> Banco:</span>
            <button
              role="radio" :aria-checked="modo === 'vibe'"
              class="flex items-center gap-1.5 rounded-md px-2.5 py-1.5 transition"
              :class="modo === 'vibe' ? 'bg-red-500/15 text-red-300' : 'text-zinc-500 hover:text-zinc-300'"
              @click="modo = 'vibe'"
            >
              <span class="h-1.5 w-1.5 rounded-full bg-red-400" /> Vibe-Code
            </button>
            <button
              role="radio" :aria-checked="modo === 'pro'"
              class="flex items-center gap-1.5 rounded-md px-2.5 py-1.5 transition"
              :class="modo === 'pro' ? 'bg-emerald-500/15 text-emerald-300' : 'text-zinc-500 hover:text-zinc-300'"
              @click="modo = 'pro'"
            >
              <span class="h-1.5 w-1.5 rounded-full bg-emerald-400" /> Profissional
            </button>
          </div>
          <button
            class="flex items-center gap-1.5 rounded-lg border px-2.5 py-1.5 text-xs transition"
            :class="painelAberto ? 'border-indigo-500/40 bg-indigo-500/10 text-indigo-300' : 'border-zinc-800 text-zinc-400 hover:text-zinc-200'"
            @click="painelAberto = !painelAberto"
          >
            <Icone nome="lab" :tamanho="14" /> Laboratório
            <span v-if="log.length" class="rounded-full bg-zinc-800 px-1.5 text-[10px] text-zinc-300">{{ log.length }}</span>
          </button>
        </div>
      </header>
      <div class="h-0.5 shrink-0 transition-colors" :class="modo === 'vibe' ? 'bg-red-500/60' : 'bg-emerald-500/60'" />

      <main class="flex-1 overflow-y-auto">
        <div class="mx-auto max-w-6xl p-4 md:p-8">
          <slot />
        </div>
      </main>
    </div>

    <!-- ============ Painel do Laboratório ============ -->
    <aside
      v-show="painelAberto"
      class="fixed inset-y-0 right-0 z-40 flex w-full max-w-sm flex-col border-l border-zinc-800 bg-zinc-950 shadow-2xl xl:static xl:shadow-none"
    >
      <div class="flex h-14 shrink-0 items-center gap-2 border-b border-zinc-800 px-4">
        <Icone nome="lab" class="text-indigo-400" />
        <span class="text-sm font-semibold">Laboratório</span>
        <button class="ml-auto rounded-md p-1 text-zinc-500 hover:bg-zinc-900 hover:text-zinc-200" aria-label="Fechar laboratório" @click="painelAberto = false">
          <Icone nome="x" />
        </button>
      </div>
      <div class="flex shrink-0 gap-1 border-b border-zinc-800 px-3 pt-2 text-xs" role="tablist">
        <button
          v-for="a in (['desafios', 'log'] as const)" :key="a" role="tab" :aria-selected="abaPainel === a"
          class="-mb-px border-b-2 px-3 pb-2" :class="abaPainel === a ? 'border-indigo-400 text-zinc-100' : 'border-transparent text-zinc-500 hover:text-zinc-300'"
          @click="abaPainel = a"
        >
          {{ a === 'desafios' ? 'Desafios desta tela' : `Log do banco (${log.length})` }}
        </button>
      </div>

      <div class="flex-1 overflow-y-auto p-4">
        <!-- Cada página "teleporta" seus desafios para cá -->
        <div v-show="abaPainel === 'desafios'" id="lab-desafios" class="space-y-4 text-sm" />

        <div v-show="abaPainel === 'log'" class="space-y-2">
          <p v-if="!log.length" class="text-sm text-zinc-500">Nada ainda. Navegue pelo sistema: cada chamada ao banco aparece aqui.</p>
          <details v-for="r in log" :key="r.id" class="group rounded-lg border border-zinc-800 bg-zinc-900/50">
            <summary class="flex cursor-pointer list-none items-center gap-2 px-3 py-2 text-xs">
              <span class="h-1.5 w-1.5 shrink-0 rounded-full" :class="r.modo === 'vibe' ? 'bg-red-400' : 'bg-emerald-400'" />
              <span class="flex-1 truncate" :class="r.erro ? 'text-red-300' : 'text-zinc-200'">{{ r.titulo }}</span>
              <span class="font-mono text-zinc-500">{{ r.ms.toFixed(0) }}ms</span>
            </summary>
            <div class="border-t border-zinc-800 px-3 py-2 text-xs text-zinc-400">
              <div>{{ hora(r.quando) }} · {{ r.modo === 'vibe' ? 'Vibe-Code' : 'Profissional' }}<span v-if="r.linhas !== null"> · {{ r.linhas.toLocaleString('pt-BR') }} linha(s)</span></div>
              <div v-if="r.erro" class="mt-1 text-red-300">Erro: {{ r.erro }}</div>
              <UnderTheHood :codigo="r.detalhe" titulo="Ver o que rodou no banco / API" />
            </div>
          </details>
        </div>
      </div>
    </aside>
  </div>
</template>
