<script setup lang="ts">
import type { Perfil } from '~/composables/useSupabase'

const props = defineProps<{ perfil: Perfil | null; tabela: 'faturamento_sem_rls' | 'faturamento_seguro'; seguro: boolean }>()
const emit = defineEmits<{ voltar: [] }>()
const { supabase, notificar } = useSupabase()
const { medir } = useLab()

interface Mes { id: number; mes: string; receita_total: number; margem_lucro: string }
const meses = ref<Mes[]>([])
const desbloqueado = computed(() => props.perfil?.role === 'admin')

// Atenção: o bloqueio desta tela é só um v-if! No banco vibe-code a tabela de
// faturamento não tem RLS: qualquer um lê os dados direto pela API.
watch([desbloqueado, () => props.tabela], async ([ok]) => {
  if (!ok) return (meses.value = [])
  const r = await medir(`Ler faturamento (${props.tabela})`, `SELECT * FROM ${props.tabela} ORDER BY id;`, () => supabase.from(props.tabela).select('*').order('id'))
  if (r.error) return notificar(r.error.message, 'erro')
  meses.value = r.data ?? []
}, { immediate: true })

const total = computed(() => meses.value.reduce((s, m) => s + Number(m.receita_total), 0))
const maior = computed(() => Math.max(1, ...meses.value.map((m) => Number(m.receita_total))))
const crescimento = computed(() => {
  const [a, b] = [meses.value.at(-2), meses.value.at(-1)]
  return a && b ? ((Number(b.receita_total) / Number(a.receita_total) - 1) * 100).toFixed(1) : '0'
})

function acaoCritica(nome: string) {
  notificar(`Simulação: "${nome}" rodaria com poder de admin. Nenhum dado real foi alterado.`, props.seguro ? 'ok' : 'erro')
}
</script>

<template>
  <div v-if="!desbloqueado" class="card flex flex-col items-center px-6 py-20 text-center">
    <span class="grid h-14 w-14 place-items-center rounded-full bg-zinc-800 text-zinc-400"><Icone nome="lock" :tamanho="24" /></span>
    <h3 class="mt-4 text-lg font-medium">Painel Administrativo Bloqueado</h3>
    <p class="mt-1 max-w-sm text-sm text-zinc-400">
      Esta área é restrita a administradores. Seu cargo atual é <b class="text-zinc-200">{{ perfil?.role ?? '—' }}</b>.
    </p>
  </div>

  <div v-else class="space-y-6">
    <div
      class="flex flex-wrap items-center gap-3 rounded-xl border px-4 py-3 text-sm"
      :class="seguro ? 'border-emerald-500/30 bg-emerald-500/10 text-emerald-200' : 'border-red-500/30 bg-red-500/10 text-red-200'"
    >
      <Icone :nome="seguro ? 'escudo' : 'alerta'" />
      <span class="flex-1">
        <b>{{ seguro ? 'Admin legítimo.' : 'Invasão bem-sucedida.' }}</b>
        {{ seguro ? 'Cargo definido por quem tem acesso ao banco.' : 'Um usuário comum se promoveu a admin pelo navegador.' }}
      </span>
      <button class="rounded-md border border-current/30 px-2.5 py-1 text-xs hover:bg-white/5" @click="emit('voltar')">↺ Voltar para role user</button>
    </div>

    <div class="grid gap-4 sm:grid-cols-3">
      <div class="card p-5">
        <div class="text-sm text-zinc-400">Receita confidencial total</div>
        <div class="mt-2 text-2xl font-semibold tabular-nums">{{ brl(total) }}</div>
        <div class="mt-1 text-xs text-emerald-400">+{{ crescimento }}% no último mês</div>
      </div>
      <div class="card p-5">
        <div class="text-sm text-zinc-400">Meses expostos</div>
        <div class="mt-2 text-2xl font-semibold tabular-nums">{{ meses.length }}</div>
        <div class="mt-1 text-xs text-zinc-500">Agosto a Dezembro</div>
      </div>
      <div class="card p-5">
        <div class="text-sm text-zinc-400">Tabela de origem</div>
        <div class="mt-2 break-all font-mono text-base">{{ tabela }}</div>
        <div class="mt-1 text-xs" :class="seguro ? 'text-emerald-400' : 'text-red-400'">{{ seguro ? 'RLS: só admins' : 'RLS desligado' }}</div>
      </div>
    </div>

    <div class="card p-5">
      <div class="mb-5 flex items-center justify-between">
        <div>
          <h3 class="font-medium">Receita mensal</h3>
          <p class="text-xs text-zinc-500">Com margem de lucro</p>
        </div>
      </div>
      <div class="space-y-3" role="list" aria-label="Receita por mês">
        <div v-for="m in meses" :key="m.id" role="listitem" class="grid grid-cols-[5rem_1fr_7rem_3rem] items-center gap-3 text-sm">
          <span class="text-zinc-400">{{ m.mes }}</span>
          <div class="h-7 rounded-md bg-zinc-800/60">
            <div class="h-7 rounded-md bg-gradient-to-r transition-all duration-700" :class="seguro ? 'from-emerald-600 to-emerald-400' : 'from-red-600 to-red-400'" :style="{ width: (100 * Number(m.receita_total)) / maior + '%' }" />
          </div>
          <span class="text-right font-medium tabular-nums">{{ brl(m.receita_total) }}</span>
          <span class="text-right text-xs text-zinc-400">{{ m.margem_lucro }}</span>
        </div>
      </div>
    </div>

    <div class="card flex flex-wrap items-center gap-3 p-5">
      <div class="flex-1">
        <h3 class="font-medium">Ações administrativas</h3>
        <p class="text-xs text-zinc-500">Operações críticas da loja</p>
      </div>
      <button class="btn" @click="acaoCritica('Exportar Base de Clientes')">⬇ Exportar Base de Clientes</button>
      <button class="btn" @click="acaoCritica('Alterar Tabela de Preços')">⚙ Alterar Tabela de Preços</button>
    </div>
  </div>
</template>
