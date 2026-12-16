<script setup lang="ts">
import { NOMES_LOJA } from '~/composables/useLab'

const { supabase, session, perfis, carregarPerfis, notificar } = useSupabase()
const { modo, tabelas, medir } = useLab()
const perfil = computed(() => (modo.value === 'vibe' ? perfis.inseguro : perfis.seguro))
const nome = ref('')
watch(perfil, (p) => (nome.value = p?.nome ?? ''), { immediate: true })
const salvando = ref(false)

// Este é o PATCH "legítimo" que o aluno captura no F12 → Network.
async function salvar() {
  salvando.value = true
  const t = tabelas.value.perfis
  const r = await medir(`Salvar nome (${t})`, `PATCH /rest/v1/${t}?id=eq.${session.value!.user.id}\n{"nome":"${nome.value}"}`, () =>
    supabase.from(t).update({ nome: nome.value }).eq('id', session.value!.user.id))
  salvando.value = false
  if (r.error) return notificar(r.error.message, 'erro')
  await carregarPerfis()
  notificar('Perfil atualizado.')
}
</script>

<template>
  <div class="space-y-6">
    <div>
      <h2 class="text-2xl font-semibold tracking-tight">Minha conta</h2>
      <p class="text-sm text-zinc-400">Gerencie suas informações pessoais</p>
    </div>

    <div class="card max-w-2xl">
      <div class="flex items-center gap-4 border-b border-zinc-800 p-5">
        <span class="grid h-14 w-14 place-items-center rounded-full bg-gradient-to-br from-zinc-600 to-zinc-800 text-lg font-semibold">{{ (perfil?.nome ?? '?').slice(0, 2).toUpperCase() }}</span>
        <div>
          <div class="font-medium">{{ perfil?.nome }}</div>
          <div class="text-sm text-zinc-500">{{ session?.user.email }}</div>
        </div>
        <span class="ml-auto rounded-full px-2.5 py-1 text-xs font-semibold uppercase" :class="perfil?.role === 'admin' ? 'bg-amber-400/15 text-amber-300' : 'bg-zinc-800 text-zinc-400'">{{ perfil?.role }}</span>
      </div>

      <form class="space-y-4 p-5" @submit.prevent="salvar">
        <label class="block">
          <span class="mb-1 block text-xs font-medium text-zinc-400">Nome de exibição</span>
          <input v-model="nome" required class="campo w-full" />
        </label>
        <div class="grid gap-4 sm:grid-cols-2">
          <label class="block">
            <span class="mb-1 block text-xs font-medium text-zinc-400">Loja</span>
            <input :value="NOMES_LOJA[perfil?.loja_id ?? '']" disabled class="campo w-full opacity-60" />
          </label>
          <label class="block">
            <span class="mb-1 block text-xs font-medium text-zinc-400">Cargo</span>
            <input :value="perfil?.role" disabled class="campo w-full opacity-60" />
            <span class="mt-1 block text-xs text-zinc-600">Definido pelo administrador</span>
          </label>
        </div>
        <div class="flex justify-end border-t border-zinc-800 pt-4">
          <button class="btn-primario" type="submit" :disabled="salvando">{{ salvando ? 'Salvando…' : 'Salvar alterações' }}</button>
        </div>
      </form>
    </div>

    <Teleport defer to="#lab-desafios">
      <LabAtaqueRole />
    </Teleport>
  </div>
</template>
