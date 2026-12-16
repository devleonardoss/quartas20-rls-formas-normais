<script setup lang="ts">
const { supabase, perfis, carregarPerfis, notificar } = useSupabase()
const { modo, tabelas } = useLab()
const perfil = computed(() => (modo.value === 'vibe' ? perfis.inseguro : perfis.seguro))

async function voltar() {
  const { error } = await supabase.rpc('resetar_lab')
  if (error) return notificar(error.message, 'erro')
  await carregarPerfis()
  notificar('Seu cargo voltou para user.')
}
</script>

<template>
  <div class="space-y-6">
    <div>
      <h2 class="text-2xl font-semibold tracking-tight">Financeiro</h2>
      <p class="text-sm text-zinc-400">Dados confidenciais da empresa</p>
    </div>
    <AdminDashboard :perfil="perfil" :tabela="tabelas.faturamento" :seguro="modo === 'pro'" @voltar="voltar" />

    <Teleport defer to="#lab-desafios">
      <LabAtaqueRole />
      <div class="lab-card">
        <div class="lab-titulo"><Icone nome="alerta" :tamanho="12" /> O cadeado é de mentira?</div>
        <p class="lab-texto">
          No banco <b class="text-red-400">Vibe-Code</b> este cadeado é só um <code>v-if</code> na tela. A tabela
          <code>faturamento_sem_rls</code> não tem RLS: com seu cargo ainda <b>user</b>, repita o "Copy as fetch" trocando a URL para
          <code>/rest/v1/faturamento_sem_rls?select=*</code> e o método para <code>GET</code> (sem body). Os dados aparecem.
          No <b class="text-emerald-400">Profissional</b> a mesma chamada devolve <code>[]</code>.
        </p>
      </div>
    </Teleport>
  </div>
</template>
