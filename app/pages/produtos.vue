<script setup lang="ts">
const { supabase, notificar } = useSupabase()
const { modo, medir } = useLab()

interface Produto { id: number; nome: string; categoria: string; fornecedor: string; preco: number }
const produtos = ref<Produto[]>([])

async function carregar() {
  if (modo.value === 'vibe') return (produtos.value = [])
  const r = await medir('Listar produtos', 'SELECT * FROM produtos ORDER BY id;', () => supabase.from('produtos').select('*').order('id'))
  produtos.value = r.data ?? []
}
onMounted(carregar)
watch(modo, carregar)

const novo = ref<Omit<Produto, 'id'> | null>(null)
const erroVibe = ref(false)
function abrirNovo() {
  novo.value = { nome: 'Webcam 4K', categoria: 'Periféricos', fornecedor: 'CamTech', preco: 599.9 }
  erroVibe.value = false
}
async function salvar() {
  if (modo.value === 'vibe') return (erroVibe.value = true)
  const r = await medir(`Cadastrar produto "${novo.value!.nome}"`, `INSERT INTO produtos (nome, categoria, fornecedor, preco)\nVALUES ('${novo.value!.nome}', '${novo.value!.categoria}', '${novo.value!.fornecedor}', ${novo.value!.preco})\nRETURNING id;`, () =>
    supabase.from('produtos').insert(novo.value!).select('id').single())
  if (r.error) return notificar(r.error.message, 'erro')
  notificar(`Produto cadastrado com o código #${r.data.id}.`)
  novo.value = null
  carregar()
}
</script>

<template>
  <div class="space-y-6">
    <div class="flex flex-wrap items-end justify-between gap-3">
      <div>
        <h2 class="text-2xl font-semibold tracking-tight">Produtos</h2>
        <p class="text-sm text-zinc-400">Catálogo da loja</p>
      </div>
      <button class="btn-primario" @click="abrirNovo"><Icone nome="mais" :tamanho="14" /> Novo produto</button>
    </div>

    <div v-if="modo === 'vibe'" class="card flex flex-col items-center px-6 py-16 text-center">
      <span class="grid h-12 w-12 place-items-center rounded-full bg-zinc-800 text-zinc-400"><Icone nome="produtos" :tamanho="22" /></span>
      <h3 class="mt-4 font-medium">Nenhum catálogo de produtos</h3>
      <p class="mt-1 max-w-md text-sm text-zinc-400">
        Neste banco os produtos só existem escritos dentro dos pedidos (<code>itens_texto</code>). Não há onde guardar um produto que ainda não foi vendido.
      </p>
    </div>

    <div v-else class="grid gap-4 sm:grid-cols-2 xl:grid-cols-3">
      <div v-for="p in produtos" :key="p.id" class="card flex items-start gap-4 p-4">
        <span class="grid h-12 w-12 shrink-0 place-items-center rounded-lg bg-zinc-800 text-zinc-400"><Icone nome="produtos" :tamanho="20" /></span>
        <div class="min-w-0 flex-1">
          <div class="flex items-start justify-between gap-2">
            <h3 class="truncate font-medium">{{ p.nome }}</h3>
            <span class="font-mono text-xs text-zinc-600">#{{ p.id }}</span>
          </div>
          <div class="text-xs text-zinc-500">{{ p.categoria }} · {{ p.fornecedor }}</div>
          <div class="mt-2 font-semibold tabular-nums">{{ brl(p.preco) }}</div>
        </div>
      </div>
    </div>

    <Modal v-if="novo" titulo="Novo produto" descricao="Cadastre um produto antes da primeira venda" @fechar="novo = null">
      <form id="form-produto" class="grid grid-cols-2 gap-3" @submit.prevent="salvar">
        <label class="col-span-2 block"><span class="mb-1 block text-xs font-medium text-zinc-400">Nome</span><input v-model="novo.nome" required class="campo w-full" /></label>
        <label class="block"><span class="mb-1 block text-xs font-medium text-zinc-400">Categoria</span><input v-model="novo.categoria" required class="campo w-full" /></label>
        <label class="block"><span class="mb-1 block text-xs font-medium text-zinc-400">Fornecedor</span><input v-model="novo.fornecedor" required class="campo w-full" /></label>
        <label class="col-span-2 block"><span class="mb-1 block text-xs font-medium text-zinc-400">Preço (R$)</span><input v-model.number="novo.preco" type="number" step="0.01" min="0" required class="campo w-full" /></label>
      </form>
      <div v-if="erroVibe" class="mt-4 flex gap-3 rounded-lg border border-red-500/30 bg-red-500/10 p-3 text-sm text-red-200">
        <Icone nome="alerta" class="mt-0.5 text-red-400" />
        <div>
          <b>Não foi possível salvar.</b> Não existe tabela de produtos. Para a Webcam "existir" seria preciso inventar um pedido falso,
          sem cliente e sem valor, sujando todos os relatórios.
        </div>
      </div>
      <template #rodape>
        <button class="btn" @click="novo = null">Cancelar</button>
        <button class="btn-primario" form="form-produto" type="submit">Cadastrar produto</button>
      </template>
    </Modal>

    <!-- ======== Laboratório ======== -->
    <Teleport defer to="#lab-desafios">
      <div class="lab-card">
        <div class="lab-titulo"><Icone nome="lab" :tamanho="12" /> 2FN · Anomalia de inserção</div>
        <p class="lab-texto">
          Categoria e fornecedor são informações <b>do produto</b>. No tabelão elas foram coladas em cada <b>pedido</b>
          (<code>categoria_principal</code>, <code>fornecedor_produto</code>), então um produto só existe se alguém comprou.
        </p>
        <ol class="lab-passos">
          <li>No banco <b class="text-red-400">Vibe-Code</b>, clique em <b>Novo produto</b> e tente salvar a Webcam 4K.</li>
          <li>Troque para <b class="text-emerald-400">Profissional</b> e salve de novo: ela ganha um código na hora.</li>
        </ol>
        <p class="mt-2 text-xs text-zinc-500">O botão Resetar remove os produtos de teste.</p>
      </div>
    </Teleport>
  </div>
</template>
