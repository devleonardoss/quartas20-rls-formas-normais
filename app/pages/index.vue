<script setup lang="ts">
import { NOMES_LOJA } from '~/composables/useLab'

const { supabase, perfis } = useSupabase()
const { modo, tabelas, medir } = useLab()
const loja = computed(() => perfis.seguro?.loja_id ?? 'loja_a')
const nome = computed(() => (modo.value === 'vibe' ? perfis.inseguro : perfis.seguro)?.nome ?? '')

const totalPedidos = ref<number | null>(null)
const recentes = ref<PedidoLinha[]>([])
const carregando = ref(true)
// As RPCs medem os DOIS bancos de uma vez; a tela mostra o lado do modo atual.
const mouse = ref<any>(null)
const btree = ref<any>(null)
const disco = ref<any>(null)

async function carregarLista() {
  carregando.value = true
  const t = tabelas.value.pedidos
  const [c, r] = await Promise.all([
    medir(`Contar pedidos (${t})`, `SELECT count(*) FROM ${t} WHERE loja_id = '${loja.value}';`, () =>
      supabase.from(t).select('id', { count: 'exact', head: true }).eq('loja_id', loja.value)),
    medir(
      `Pedidos pagos recentes (${t})`,
      `SELECT ... FROM ${t}${modo.value === 'pro' ? '\n  JOIN clientes ... JOIN itens_pedido ... JOIN produtos ...' : ''}\nWHERE loja_id = '${loja.value}' AND status = 'pago'\nORDER BY criado_em DESC LIMIT 8;`,
      () =>
        supabase.from(t).select(modo.value === 'vibe' ? SELECT_VIBE : SELECT_PRO)
          .eq('loja_id', loja.value).eq('status', 'pago').order('criado_em', { ascending: false }).limit(8),
    ),
  ])
  totalPedidos.value = c.count ?? null
  recentes.value = (r.data ?? []).map(paraLinha)
  carregando.value = false
}

async function carregarMetricas() {
  const [m, b, d] = await Promise.all([
    medir('RPC comparar_1fn_mouse_gamer()', "SELECT count(*) FROM pedidos_vibe WHERE itens_texto ILIKE '%Mouse Gamer%';\nSELECT sum(quantidade) FROM itens_pedido WHERE produto_id = 1;", () => supabase.rpc('comparar_1fn_mouse_gamer')),
    medir('RPC benchmark_indices_btree()', 'EXPLAIN (ANALYZE, BUFFERS) nas duas tabelas de pedidos', () => supabase.rpc('benchmark_indices_btree')),
    medir('RPC comparar_tamanho_tabelas()', 'SELECT pg_total_relation_size(...) das tabelas dos dois cenários', () => supabase.rpc('comparar_tamanho_tabelas')),
  ])
  mouse.value = m.data
  btree.value = b.data
  disco.value = d.data
}

onMounted(() => Promise.all([carregarLista(), carregarMetricas()]))
watch(modo, carregarLista)

const lado = computed(() => modo.value)
const saudacao = computed(() => {
  const h = new Date().getHours()
  return h < 12 ? 'Bom dia' : h < 18 ? 'Boa tarde' : 'Boa noite'
})
</script>

<template>
  <div class="space-y-6">
    <div class="flex flex-wrap items-end justify-between gap-3">
      <div>
        <h2 class="text-2xl font-semibold tracking-tight">{{ saudacao }}, {{ nome }}</h2>
        <p class="text-sm text-zinc-400">Resumo da {{ NOMES_LOJA[loja] }}</p>
      </div>
      <NuxtLink to="/pedidos" class="btn">Ver todos os pedidos →</NuxtLink>
    </div>

    <!-- KPIs -->
    <div class="grid gap-4 sm:grid-cols-2 xl:grid-cols-4">
      <div class="card p-5">
        <div class="flex items-center justify-between text-sm text-zinc-400">Pedidos <Icone nome="pedidos" class="text-zinc-600" /></div>
        <div class="mt-2 text-2xl font-semibold tabular-nums">{{ totalPedidos === null ? '—' : num(totalPedidos) }}</div>
        <div class="mt-1 text-xs text-zinc-500">últimos 12 meses</div>
      </div>
      <div class="card p-5">
        <div class="flex items-center justify-between text-sm text-zinc-400">Mouse Gamer vendidos <Icone nome="produtos" class="text-zinc-600" /></div>
        <div class="mt-2 text-2xl font-semibold tabular-nums">{{ mouse ? num(mouse[lado].resultado) : '—' }}</div>
        <div class="mt-1 text-xs text-zinc-500">produto mais vendido · unidades</div>
      </div>
      <div class="card p-5">
        <div class="flex items-center justify-between text-sm text-zinc-400">Carregamento do painel <Icone nome="raio" class="text-zinc-600" /></div>
        <div class="mt-2 text-2xl font-semibold tabular-nums">{{ btree ? `${num(btree[lado].execution_time_ms)} ms` : '—' }}</div>
        <div class="mt-1 text-xs text-zinc-500">tempo da consulta no banco</div>
      </div>
      <div class="card p-5">
        <div class="flex items-center justify-between text-sm text-zinc-400">Uso do banco <Icone nome="banco" class="text-zinc-600" /></div>
        <div class="mt-2 text-2xl font-semibold tabular-nums">{{ disco ? disco[lado].total_pretty : '—' }}</div>
        <div class="mt-1 text-xs text-zinc-500">dados + índices · plano gratuito 500 MB</div>
      </div>
    </div>

    <!-- Pedidos recentes -->
    <div class="card overflow-hidden">
      <div class="flex flex-wrap items-center justify-between gap-2 border-b border-zinc-800 px-5 py-4">
        <div>
          <h3 class="font-medium">Pedidos pagos recentes</h3>
          <p class="text-xs text-zinc-500">Os últimos pagamentos confirmados da sua loja</p>
        </div>
        <PerfChip :m="btree?.[lado]" />
      </div>
      <div class="overflow-x-auto">
        <table class="tabela">
          <thead><tr><th>Pedido</th><th>Cliente</th><th>Itens</th><th>Data</th><th class="text-right">Valor</th></tr></thead>
          <tbody>
            <tr v-if="carregando"><td colspan="5" class="text-center text-zinc-500">Carregando…</td></tr>
            <tr v-for="p in recentes" v-else :key="p.id">
              <td class="font-mono text-xs text-zinc-400">#{{ p.id }}</td>
              <td><div class="font-medium">{{ p.cliente }}</div><div class="text-xs text-zinc-500">{{ p.email }}</div></td>
              <td class="max-w-xs truncate text-zinc-400">{{ p.itens }}</td>
              <td class="whitespace-nowrap text-zinc-400">{{ dataHora(p.data) }}</td>
              <td class="text-right font-medium tabular-nums">{{ brl(p.valor) }}</td>
            </tr>
          </tbody>
        </table>
      </div>
    </div>

    <!-- ======== Laboratório ======== -->
    <Teleport defer to="#lab-desafios">
      <div class="lab-card">
        <div class="lab-titulo"><Icone nome="lab" :tamanho="12" /> 1FN · Dados atômicos</div>
        <p class="lab-texto">
          O card <b>"Mouse Gamer vendidos"</b> mostra números diferentes em cada banco. No tabelão o item está escrito em texto
          (<code>Mouse Gamer (2x)</code>), então o banco só consegue <b>contar pedidos</b>, não somar unidades.
        </p>
        <div v-if="mouse" class="lab-vs">
          <div class="lab-vibe"><div class="lab-rotulo text-red-400">Vibe-Code</div><div class="text-lg font-semibold">{{ num(mouse.vibe.resultado) }}</div><div class="text-xs text-zinc-500">pedidos · {{ mouse.vibe.tempo_ms }} ms</div></div>
          <div class="lab-pro"><div class="lab-rotulo text-emerald-400">Profissional</div><div class="text-lg font-semibold">{{ num(mouse.pro.resultado) }}</div><div class="text-xs text-zinc-500">unidades · {{ mouse.pro.tempo_ms }} ms</div></div>
        </div>
        <p v-if="mouse" class="mt-2 text-xs text-red-300">O relatório do tabelão erra por {{ num(mouse.diferenca_unidades) }} unidades.</p>
      </div>

      <div class="lab-card">
        <div class="lab-titulo"><Icone nome="raio" :tamanho="12" /> Índice B-Tree composto</div>
        <p class="lab-texto">
          A tabela "Pedidos pagos recentes" filtra por loja e status e ordena por data. Sem índice, o banco
          <b>lê o livro página por página</b>. Com o índice <code>(loja_id, status, criado_em DESC)</code> ele vai direto ao ponto.
        </p>
        <div v-if="btree" class="lab-vs">
          <div class="lab-vibe"><div class="lab-rotulo text-red-400">Vibe-Code</div><div class="text-lg font-semibold">{{ num(btree.vibe.execution_time_ms) }} ms</div><div class="text-xs text-zinc-500">Seq Scan · {{ num(btree.vibe.rows_removed) }} linhas descartadas</div></div>
          <div class="lab-pro"><div class="lab-rotulo text-emerald-400">Profissional</div><div class="text-lg font-semibold">{{ num(btree.pro.execution_time_ms) }} ms</div><div class="text-xs text-zinc-500">{{ btree.pro.scan_type }}</div></div>
        </div>
        <p v-if="btree" class="mt-2 text-xs text-emerald-300">
          ⚡ {{ Math.round(btree.vibe.execution_time_ms / Math.max(btree.pro.execution_time_ms, 0.001)) }}x mais rápido com índice
        </p>
        <UnderTheHood v-if="btree" titulo="Ver os planos de execução" :codigo="`-- VIBE-CODE\n${btree.vibe.plano_resumo}\n\n-- PROFISSIONAL\n${btree.pro.plano_resumo}`" />
      </div>

      <div class="lab-card">
        <div class="lab-titulo"><Icone nome="banco" :tamanho="12" /> Peso em disco</div>
        <p class="lab-texto">
          Surpresa: com os índices, o banco profissional <b>ocupa mais espaço</b>. Índice custa disco (e deixa a escrita um pouco mais lenta).
          A normalização não serve para economizar espaço, serve para <b>não corromper dados</b>. Veja as telas Pedidos e Clientes.
        </p>
        <div v-if="disco" class="lab-vs">
          <div class="lab-vibe"><div class="lab-rotulo text-red-400">Vibe-Code</div><div class="text-sm">dados {{ disco.vibe.dados_pretty }}</div><div class="text-sm">total {{ disco.vibe.total_pretty }}</div></div>
          <div class="lab-pro"><div class="lab-rotulo text-emerald-400">Profissional</div><div class="text-sm">dados {{ disco.pro.dados_pretty }}</div><div class="text-sm">total {{ disco.pro.total_pretty }}</div></div>
        </div>
      </div>
    </Teleport>
  </div>
</template>
