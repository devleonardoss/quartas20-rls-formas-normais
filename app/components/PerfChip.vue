<script setup lang="ts">
// Selo de desempenho com a medição REAL do PostgreSQL (EXPLAIN ANALYZE).
defineProps<{ m: { execution_time_ms: number; scan_type: string; rows_removed: number; index_name: string | null } | null | undefined }>()
</script>

<template>
  <span v-if="!m" class="inline-flex items-center gap-1.5 rounded-full border border-zinc-800 px-2.5 py-1 text-xs text-zinc-500">
    <span class="h-1.5 w-1.5 animate-pulse rounded-full bg-zinc-500" /> medindo…
  </span>
  <span
    v-else
    class="inline-flex items-center gap-1.5 rounded-full border px-2.5 py-1 text-xs"
    :class="m.scan_type.startsWith('Seq') ? 'border-red-500/30 bg-red-500/10 text-red-300' : 'border-emerald-500/30 bg-emerald-500/10 text-emerald-300'"
    :title="m.scan_type.startsWith('Seq') ? `Leu a tabela inteira e descartou ${m.rows_removed.toLocaleString('pt-BR')} linhas` : `Usou o índice ${m.index_name}`"
  >
    <Icone :nome="m.scan_type.startsWith('Seq') ? 'alerta' : 'raio'" :tamanho="12" />
    {{ m.execution_time_ms.toLocaleString('pt-BR') }} ms no banco · {{ m.scan_type.startsWith('Seq') ? 'Seq Scan' : 'Índice' }}
  </span>
</template>
