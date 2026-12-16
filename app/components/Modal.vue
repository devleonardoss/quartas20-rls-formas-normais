<script setup lang="ts">
defineProps<{ titulo: string; descricao?: string }>()
const emit = defineEmits<{ fechar: [] }>()
const onKey = (e: KeyboardEvent) => e.key === 'Escape' && emit('fechar')
onMounted(() => window.addEventListener('keydown', onKey))
onBeforeUnmount(() => window.removeEventListener('keydown', onKey))
</script>

<template>
  <Teleport to="body">
    <div class="fixed inset-0 z-50 flex items-center justify-center bg-black/60 p-4 backdrop-blur-sm" @click.self="emit('fechar')">
      <div role="dialog" aria-modal="true" :aria-label="titulo" class="w-full max-w-md rounded-2xl border border-zinc-800 bg-zinc-900 shadow-2xl">
        <div class="flex items-start justify-between border-b border-zinc-800 p-5">
          <div>
            <h2 class="font-semibold">{{ titulo }}</h2>
            <p v-if="descricao" class="mt-0.5 text-sm text-zinc-400">{{ descricao }}</p>
          </div>
          <button class="rounded-md p-1 text-zinc-500 hover:bg-zinc-800 hover:text-zinc-200" aria-label="Fechar" @click="emit('fechar')">
            <Icone nome="x" />
          </button>
        </div>
        <div class="p-5"><slot /></div>
        <div v-if="$slots.rodape" class="flex justify-end gap-2 border-t border-zinc-800 p-4"><slot name="rodape" /></div>
      </div>
    </div>
  </Teleport>
</template>
