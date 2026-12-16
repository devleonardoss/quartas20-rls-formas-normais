<script setup lang="ts">
import { NOMES_LOJA } from '~/composables/useLab'

const { supabase, perfis, url, notificar } = useSupabase()
const { modo, tabelas, medir } = useLab()
const loja = computed(() => perfis.seguro?.loja_id ?? 'loja_a')
const outraLoja = computed(() => (loja.value === 'loja_a' ? 'loja_b' : 'loja_a'))

const POR_PAGINA = 20
const status = ref<'' | 'pago' | 'pendente' | 'cancelado'>('')
const busca = ref('')
const pagina = ref(0)
const total = ref(0)
const linhas = ref<PedidoLinha[]>([])
const carregando = ref(false)

async function carregar() {
  carregando.value = true
  const t = tabelas.value.pedidos
  const vibe = modo.value === 'vibe'
  const colunaNome = vibe ? 'cliente_nome' : 'clientes.nome'
  const r = await medir(
    `Listar pedidos (${t})`,
    `SELECT ... FROM ${t}${vibe ? '' : ' JOIN clientes ...'}\nWHERE loja_id = '${loja.value}'${status.value ? ` AND status = '${status.value}'` : ''}${busca.value ? ` AND ${colunaNome} ILIKE '%${busca.value}%'` : ''}\nORDER BY criado_em DESC LIMIT ${POR_PAGINA} OFFSET ${pagina.value * POR_PAGINA};`,
    () => {
      let q = supabase.from(t).select(vibe ? SELECT_VIBE : SELECT_PRO, { count: 'exact' }).eq('loja_id', loja.value)
      if (status.value) q = q.eq('status', status.value)
      if (busca.value) q = q.ilike(colunaNome, `%${busca.value}%`)
      return q.order('criado_em', { ascending: false }).range(pagina.value * POR_PAGINA, (pagina.value + 1) * POR_PAGINA - 1)
    },
  )
  if (r.error) notificar(r.error.message, 'erro')
  linhas.value = (r.data ?? []).map(paraLinha)
  total.value = r.count ?? 0
  carregando.value = false
}
onMounted(carregar)
watch([modo, status], () => { pagina.value = 0; carregar() })
watch(pagina, carregar)
function pesquisar() { pagina.value = 0; carregar() }

// ---- Exclusão ----
const excluindo = ref<PedidoLinha | null>(null)
async function confirmarExclusao() {
  const p = excluindo.value!
  const t = tabelas.value.pedidos
  const r = await medir(`Excluir pedido #${p.id} (${t})`, `DELETE FROM ${t} WHERE id = ${p.id};${modo.value === 'pro' ? '\n-- itens_pedido saem junto (ON DELETE CASCADE); o cliente continua em clientes' : ''}`, () =>
    supabase.from(t).delete({ count: 'exact' }).eq('id', p.id))
  excluindo.value = null
  if (r.error) return notificar(r.error.message, 'erro')
  if (!r.count) return notificar('Nenhum pedido excluído: o banco não deixou (RLS).', 'erro')
  notificar(`Pedido #${p.id} excluído.`)
  carregar()
}

// ---- Laboratório: vazamento entre lojas ----
const vazamento = ref<{ vibe: any[]; pro: any[] } | null>(null)
async function tentarVazamento() {
  const [v, p] = await Promise.all([
    medir(`🚨 Pedidos da ${outraLoja.value} (pedidos_vibe)`, `curl '${url}/rest/v1/pedidos_vibe?loja_id=eq.${outraLoja.value}&limit=5'`, () =>
      supabase.from('pedidos_vibe').select('id, cliente_nome, valor_total').eq('loja_id', outraLoja.value).limit(5), 'vibe'),
    medir(`🚨 Pedidos da ${outraLoja.value} (pedidos_pro)`, `curl '${url}/rest/v1/pedidos_pro?loja_id=eq.${outraLoja.value}&limit=5'`, () =>
      supabase.from('pedidos_pro').select('id, valor_total').eq('loja_id', outraLoja.value).limit(5), 'pro'),
  ])
  vazamento.value = { vibe: v.data ?? [], pro: p.data ?? [] }
}
</script>

<template>
  <div class="space-y-6">
    <div>
      <h2 class="text-2xl font-semibold tracking-tight">Pedidos</h2>
      <p class="text-sm text-zinc-400">{{ num(total) }} pedidos encontrados na {{ NOMES_LOJA[loja] }}</p>
    </div>

    <div class="card overflow-hidden">
      <div class="flex flex-wrap items-center gap-3 border-b border-zinc-800 p-3">
        <div class="flex rounded-lg border border-zinc-800 bg-zinc-950 p-0.5 text-sm">
          <button
            v-for="s in (['', 'pago', 'pendente', 'cancelado'] as const)" :key="s"
            class="rounded-md px-3 py-1.5 capitalize transition" :class="status === s ? 'bg-zinc-800 text-zinc-100' : 'text-zinc-500 hover:text-zinc-300'"
            @click="status = s"
          >{{ s || 'Todos' }}</button>
        </div>
        <form class="relative ml-auto w-full sm:w-72" @submit.prevent="pesquisar">
          <Icone nome="busca" class="pointer-events-none absolute left-3 top-1/2 -translate-y-1/2 text-zinc-500" :tamanho="14" />
          <input v-model="busca" type="search" placeholder="Buscar por cliente e Enter" class="campo w-full pl-9" aria-label="Buscar por cliente" />
        </form>
      </div>

      <div class="overflow-x-auto">
        <table class="tabela">
          <thead><tr><th>Pedido</th><th>Cliente</th><th>Itens</th><th>Status</th><th class="text-right">Valor</th><th /></tr></thead>
          <tbody :class="carregando && 'opacity-50'">
            <tr v-if="!linhas.length && !carregando"><td colspan="6" class="py-10 text-center text-zinc-500">Nenhum pedido encontrado.</td></tr>
            <tr v-for="p in linhas" :key="p.id" class="group">
              <td class="whitespace-nowrap"><div class="font-mono text-xs text-zinc-300">#{{ p.id }}</div><div class="text-xs text-zinc-500">{{ dataHora(p.data) }}</div></td>
              <td><div class="font-medium">{{ p.cliente }}</div><div class="text-xs text-zinc-500">{{ p.email }}</div></td>
              <td class="max-w-[14rem] truncate text-zinc-400" :title="p.itens">{{ p.itens }}</td>
              <td><span class="rounded-full px-2 py-0.5 text-xs capitalize ring-1 ring-inset" :class="COR_STATUS[p.status]">{{ p.status }}</span></td>
              <td class="text-right font-medium tabular-nums">{{ brl(p.valor) }}</td>
              <td class="text-right">
                <button class="rounded-md p-1.5 text-zinc-600 opacity-0 transition hover:bg-red-500/10 hover:text-red-400 group-hover:opacity-100 focus:opacity-100" :aria-label="`Excluir pedido ${p.id}`" @click="excluindo = p">
                  <Icone nome="lixo" :tamanho="14" />
                </button>
              </td>
            </tr>
          </tbody>
        </table>
      </div>

      <div class="flex items-center justify-between border-t border-zinc-800 px-4 py-3 text-sm text-zinc-500">
        <span>Página {{ pagina + 1 }} de {{ Math.max(1, Math.ceil(total / POR_PAGINA)) }}</span>
        <div class="flex gap-2">
          <button class="btn" :disabled="pagina === 0" @click="pagina--">Anterior</button>
          <button class="btn" :disabled="(pagina + 1) * POR_PAGINA >= total" @click="pagina++">Próxima</button>
        </div>
      </div>
    </div>

    <Modal v-if="excluindo" titulo="Excluir pedido?" :descricao="`Pedido #${excluindo.id} de ${excluindo.cliente}`" @fechar="excluindo = null">
      <p class="text-sm text-zinc-400">Essa ação não pode ser desfeita (a não ser pelo botão Resetar do laboratório).</p>
      <template #rodape>
        <button class="btn" @click="excluindo = null">Cancelar</button>
        <button class="btn-perigo" @click="confirmarExclusao">Excluir pedido</button>
      </template>
    </Modal>

    <!-- ======== Laboratório ======== -->
    <Teleport defer to="#lab-desafios">
      <div class="lab-card">
        <div class="lab-titulo"><Icone nome="lab" :tamanho="12" /> 3FN · Anomalia de exclusão</div>
        <p class="lab-texto">A cliente <b>Maria Exclusão</b> tem um único pedido. O que acontece com o cadastro dela se o pedido for apagado?</p>
        <ol class="lab-passos">
          <li>Selecione o banco <b class="text-red-400">Vibe-Code</b> no topo.</li>
          <li>Busque por <code>Maria</code> e exclua o pedido <b>#100000</b>.</li>
          <li>Vá em <NuxtLink to="/clientes" class="text-indigo-300 underline">Clientes</NuxtLink> e busque <code>Maria</code>: ela <b>sumiu</b>.</li>
          <li>Repita no banco <b class="text-emerald-400">Profissional</b>: o pedido some, a cliente <b>continua</b>.</li>
        </ol>
        <p class="mt-2 text-xs text-zinc-500">No tabelão o cliente só existe "dentro" dos pedidos. Use <b>Resetar</b> (menu lateral) para recriar o pedido.</p>
      </div>

      <div class="lab-card">
        <div class="lab-titulo"><Icone nome="escudo" :tamanho="12" /> RLS · Vazamento entre lojas</div>
        <p class="lab-texto">
          A lista acima filtra <code>loja_id = '{{ loja }}'</code>, mas <b>o filtro está no navegador</b>. Um curioso pode
          editar a requisição e pedir os pedidos da <b>{{ NOMES_LOJA[outraLoja] }}</b>.
        </p>
        <button class="btn mt-3 w-full !border-red-500/40 !text-red-300" @click="tentarVazamento">🚨 Pedir pedidos da outra loja</button>
        <div v-if="vazamento" class="lab-vs">
          <div class="lab-vibe">
            <div class="lab-rotulo text-red-400">pedidos_vibe</div>
            <div class="text-lg font-semibold">{{ vazamento.vibe.length }} vazados</div>
            <div v-for="p in vazamento.vibe" :key="p.id" class="truncate text-xs text-red-200/80">{{ p.cliente_nome }} · {{ brl(p.valor_total) }}</div>
          </div>
          <div class="lab-pro">
            <div class="lab-rotulo text-emerald-400">pedidos_pro</div>
            <div class="text-lg font-semibold">{{ vazamento.pro.length }} registros</div>
            <div class="text-xs text-emerald-300/80">Bloqueado pela policy do PostgreSQL</div>
          </div>
        </div>
        <UnderTheHood titulo="Ver a policy que protege" codigo="CREATE POLICY &quot;pedidos_select_minha_loja&quot; ON pedidos_pro
  FOR SELECT TO authenticated
  USING (loja_id = (SELECT public.minha_loja_id()));" />
      </div>
    </Teleport>
  </div>
</template>
