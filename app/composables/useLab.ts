// Estado do "laboratório": qual banco o sistema está usando e o log de tudo o que rodou.
export type Modo = 'vibe' | 'pro'

export interface Registro {
  id: number
  quando: Date
  modo: Modo
  titulo: string
  detalhe: string
  ms: number
  linhas: number | null
  erro: string | null
}

export const NOMES_LOJA: Record<string, string> = { loja_a: 'TechStore Alpha', loja_b: 'MegaShop Beta' }

const modo = ref<Modo>((import.meta.client && (localStorage.getItem('lab-modo') as Modo)) || 'pro')
watch(modo, (m) => localStorage.setItem('lab-modo', m))
const log = ref<Registro[]>([])
const painelAberto = ref(true)
let seq = 0

export function useLab() {
  const tabelas = computed(() =>
    modo.value === 'vibe'
      ? ({ pedidos: 'pedidos_vibe', perfis: 'perfis_inseguro', faturamento: 'faturamento_sem_rls' } as const)
      : ({ pedidos: 'pedidos_pro', perfis: 'perfis_seguro', faturamento: 'faturamento_seguro' } as const),
  )

  // Executa uma chamada ao Supabase, mede a ida e volta e registra no log.
  async function medir<R extends { data?: any; error: any; count?: number | null }>(
    titulo: string,
    detalhe: string,
    chamada: () => PromiseLike<R>,
    modoDoRegistro: Modo = modo.value,
  ): Promise<R> {
    const t = performance.now()
    const r = await chamada()
    log.value.unshift({
      id: ++seq,
      quando: new Date(),
      modo: modoDoRegistro,
      titulo,
      detalhe,
      ms: performance.now() - t,
      linhas: r.count ?? (Array.isArray(r.data) ? r.data.length : r.data ? 1 : null),
      erro: r.error?.message ?? null,
    })
    if (log.value.length > 60) log.value.pop()
    return r
  }

  return { modo, tabelas, log, painelAberto, medir }
}
