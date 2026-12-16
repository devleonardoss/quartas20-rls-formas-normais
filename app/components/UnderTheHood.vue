<script setup lang="ts">
const props = defineProps<{ codigo: string; titulo?: string }>()
const copiado = ref(false)

async function copiar() {
  await navigator.clipboard.writeText(props.codigo)
  copiado.value = true
  setTimeout(() => (copiado.value = false), 1500)
}
</script>

<template>
  <details class="group mt-4 rounded-lg border border-zinc-800 bg-zinc-950/60 text-sm">
    <summary class="cursor-pointer select-none px-3 py-2 text-zinc-400 hover:text-zinc-200">
      <span class="inline-block transition-transform group-open:rotate-90">▸</span>
      {{ titulo || 'Ver o que rodou no banco / API' }}
    </summary>
    <div class="relative border-t border-zinc-800">
      <button
        class="absolute right-2 top-2 rounded border border-zinc-700 bg-zinc-900 px-2 py-1 text-xs text-zinc-300 hover:bg-zinc-800"
        @click="copiar"
      >
        {{ copiado ? '✓ Copiado' : 'Copiar' }}
      </button>
      <pre class="overflow-x-auto p-3 pr-20 font-mono text-xs leading-relaxed text-zinc-300">{{ codigo }}</pre>
    </div>
  </details>
</template>
