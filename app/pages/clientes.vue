<script setup lang="ts">
import { NOMES_LOJA } from '~/composables/useLab'

const { supabase, perfis, notificar } = useSupabase()
const { modo, medir } = useLab()
const loja = computed(() => perfis.seguro?.loja_id ?? 'loja_a')

interface Cliente { id: number; nome: string; email: string }
const busca = ref('')
const termoAtual = ref('')
const clientes = ref<Cliente[]>([])
const carregando = ref(false)
const trgm = ref<any>(null)

async function carregar() {
  carregando.value = true
  termoAtual.value = busca.value.trim()
  const termo = termoAtual.value
  if (modo.value === 'vibe') {
    // Sem tabela de clientes: o jeito vibe-code "descobre" os clientes lendo os pedidos.
    const r = await medir(
      'Listar clientes (via pedidos_vibe)',
      `SELECT cliente_id, cliente_nome, cliente_email FROM pedidos_vibe\nWHERE loja_id = '${loja.value}'${termo ? ` AND cliente_nome ILIKE '%${termo}%'` : ''}\nLIMIT 1000;  -- e remove duplicados no navegador`,
      () => {
        let q = supabase.from('pedidos_vibe').select('cliente_id, cliente_nome, cliente_email').eq('loja_id', loja.value)
        if (termo) q = q.ilike('cliente_nome', `%${termo}%`)
        return q.limit(1000)
      },
    )
    const vistos = new Map<number, Cliente>()
    for (const p of r.data ?? []) if (!vistos.has(p.cliente_id)) vistos.set(p.cliente_id, { id: p.cliente_id, nome: p.cliente_nome, email: p.cliente_email })
    clientes.value = [...vistos.values()].sort((a, b) => a.nome.localeCompare(b.nome)).slice(0, 50)
  } else {
    const r = await medir(
      'Listar clientes (clientes)',
      `SELECT id, nome, email FROM clientes${termo ? `\nWHERE nome ILIKE '%${termo}%'` : ''}\nORDER BY nome LIMIT 50;  -- o RLS já filtra a sua loja`,
      () => {
        let q = supabase.from('clientes').select('id, nome, email')
        if (termo) q = q.ilike('nome', `%${termo}%`)
        return q.order('nome').limit(50)
      },
    )
    clientes.value = r.data ?? []
  }
  carregando.value = false

  trgm.value = null
  if (termo.length >= 3) {
    const b = await medir(`RPC benchmark_indices_trigram('${termo}')`, 'EXPLAIN (ANALYZE, BUFFERS) da busca nos dois bancos', () =>
      supabase.rpc('benchmark_indices_trigram', { termo }))
    trgm.value = b.data
  }
}
onMounted(carregar)
watch(modo, carregar)

// ---- Edição de e-mail ----
const editando = ref<Cliente | null>(null)
const novoEmail = ref('')
const salvando = ref(false)
function abrir(c: Cliente) { editando.value = c; novoEmail.value = c.email }
async function salvar() {
  const c = editando.value!
  salvando.value = true
  const vibe = modo.value === 'vibe'
  const t0 = performance.now()
  const r = vibe
    ? await medir(`Atualizar e-mail de ${c.nome} (pedidos_vibe)`, `UPDATE pedidos_vibe SET cliente_email = '${novoEmail.value}'\nWHERE cliente_id = ${c.id};  -- uma vez em CADA pedido do cliente`, () =>
        supabase.from('pedidos_vibe').update({ cliente_email: novoEmail.value }, { count: 'exact' }).eq('cliente_id', c.id))
    : await medir(`Atualizar e-mail de ${c.nome} (clientes)`, `UPDATE clientes SET email = '${novoEmail.value}' WHERE id = ${c.id};`, () =>
        supabase.from('clientes').update({ email: novoEmail.value }, { count: 'exact' }).eq('id', c.id))
  const ms = performance.now() - t0
  salvando.value = false
  if (r.error) return notificar(r.error.message, 'erro')
  editando.value = null
  notificar(`E-mail atualizado: ${num(r.count ?? 0)} ${r.count === 1 ? 'registro alterado' : 'registros alterados'} em ${ms.toFixed(0)} ms.`, r.count === 1 ? 'ok' : 'erro')
  carregar()
}

const iniciais = (n: string) => n.split(' ').map((p) => p[0]).slice(0, 2).join('')
</script>

<template>
  <div class="space-y-6">
    <div>
      <h2 class="text-2xl font-semibold tracking-tight">Clientes</h2>
      <p class="text-sm text-zinc-400">Clientes da {{ NOMES_LOJA[loja] }}</p>
    </div>

    <div class="card overflow-hidden">
      <div class="flex flex-wrap items-center gap-3 border-b border-zinc-800 p-3">
        <form class="relative w-full sm:w-80" @submit.prevent="carregar">
          <Icone nome="busca" class="pointer-events-none absolute left-3 top-1/2 -translate-y-1/2 text-zinc-500" :tamanho="14" />
          <input v-model="busca" type="search" placeholder="Buscar por nome (ex.: Silva) e Enter" class="campo w-full pl-9" aria-label="Buscar cliente por nome" />
        </form>
        <div class="ml-auto"><PerfChip v-if="termoAtual.length >= 3" :m="trgm?.[modo]" /></div>
      </div>

      <div class="overflow-x-auto">
        <table class="tabela">
          <thead><tr><th>Cliente</th><th>E-mail</th><th>Código</th><th /></tr></thead>
          <tbody :class="carregando && 'opacity-50'">
            <tr v-if="!clientes.length && !carregando">
              <td colspan="4" class="py-10 text-center text-zinc-500">
                Nenhum cliente encontrado{{ termoAtual ? ` para "${termoAtual}"` : '' }}.
              </td>
            </tr>
            <tr v-for="c in clientes" :key="c.id">
              <td>
                <div class="flex items-center gap-3">
                  <span class="grid h-8 w-8 place-items-center rounded-full bg-zinc-800 text-xs font-medium text-zinc-300">{{ iniciais(c.nome) }}</span>
                  <span class="font-medium">{{ c.nome }}</span>
                </div>
              </td>
              <td class="text-zinc-400">{{ c.email }}</td>
              <td class="font-mono text-xs text-zinc-500">#{{ c.id }}</td>
              <td class="text-right"><button class="btn !py-1 text-xs" @click="abrir(c)"><Icone nome="editar" :tamanho="12" /> Editar</button></td>
            </tr>
          </tbody>
        </table>
      </div>
    </div>

    <Modal v-if="editando" titulo="Editar cliente" :descricao="`${editando.nome} · #${editando.id}`" @fechar="editando = null">
      <form id="form-cliente" class="space-y-3" @submit.prevent="salvar">
        <label class="block">
          <span class="mb-1 block text-xs font-medium text-zinc-400">Nome</span>
          <input :value="editando.nome" disabled class="campo w-full opacity-60" />
        </label>
        <label class="block">
          <span class="mb-1 block text-xs font-medium text-zinc-400">E-mail</span>
          <input v-model="novoEmail" type="email" required class="campo w-full" />
        </label>
      </form>
      <template #rodape>
        <button class="btn" @click="editando = null">Cancelar</button>
        <button class="btn-primario" form="form-cliente" type="submit" :disabled="salvando">{{ salvando ? 'Salvando…' : 'Salvar alterações' }}</button>
      </template>
    </Modal>

    <!-- ======== Laboratório ======== -->
    <Teleport defer to="#lab-desafios">
      <div class="lab-card">
        <div class="lab-titulo"><Icone nome="lab" :tamanho="12" /> 3FN · Anomalia de atualização</div>
        <p class="lab-texto">O cliente <b>João Silva</b> tem cerca de 5.000 pedidos. Quantas linhas o banco reescreve para trocar o e-mail dele?</p>
        <ol class="lab-passos">
          <li>Busque <code>João</code> e clique em <b>Editar</b>.</li>
          <li>Troque o e-mail para <code>joao.novo@email.com</code> e salve.</li>
          <li>Leia a notificação: ~5.000 registros no <b class="text-red-400">Vibe-Code</b>, 1 no <b class="text-emerald-400">Profissional</b>.</li>
        </ol>
        <p class="mt-2 text-xs text-zinc-500">No tabelão o e-mail está copiado em cada pedido. Se uma das 5.000 escritas falhar, o João fica com dois e-mails.</p>
      </div>

      <div class="lab-card">
        <div class="lab-titulo"><Icone nome="raio" :tamanho="12" /> Busca ILIKE '%termo%' · GIN pg_trgm</div>
        <p class="lab-texto">
          Buscar um nome "em qualquer posição" é como procurar no dicionário palavras que <b>terminam</b> em "silva": a ordem alfabética
          (índice B-Tree) não ajuda. O <code>pg_trgm</code> quebra o texto em pedaços de 3 letras e o índice GIN os encontra na hora.
        </p>
        <div v-if="trgm" class="lab-vs">
          <div class="lab-vibe"><div class="lab-rotulo text-red-400">Vibe-Code</div><div class="text-lg font-semibold">{{ num(trgm.vibe.execution_time_ms) }} ms</div><div class="text-xs text-zinc-500">{{ trgm.vibe.scan_type }} · {{ num(trgm.vibe.rows_removed) }} descartadas</div></div>
          <div class="lab-pro"><div class="lab-rotulo text-emerald-400">Profissional</div><div class="text-lg font-semibold">{{ num(trgm.pro.execution_time_ms) }} ms</div><div class="text-xs text-zinc-500">Índice GIN</div></div>
        </div>
        <p v-else class="mt-2 text-xs text-zinc-500">Faça uma busca com 3 letras ou mais para medir.</p>
        <p class="mt-2 text-xs text-zinc-500">
          Compare <code>Silva</code> (comum: o tabelão acha 20 logo no início e pode até ganhar) com <code>Exclusão</code>
          (raro: o tabelão lê as 100 mil linhas). Teste sempre o pior caso.
        </p>
        <UnderTheHood v-if="trgm" titulo="Ver os planos de execução" :codigo="`-- VIBE-CODE\n${trgm.vibe.sql}\n${trgm.vibe.plano_resumo}\n\n-- PROFISSIONAL\n${trgm.pro.sql}\n${trgm.pro.plano_resumo}`" />
      </div>
    </Teleport>
  </div>
</template>
