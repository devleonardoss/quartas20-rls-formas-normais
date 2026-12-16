export const brl = (n: number | string) => Number(n).toLocaleString('pt-BR', { style: 'currency', currency: 'BRL' })
export const num = (n: number | string) => Number(n).toLocaleString('pt-BR')
export const dataHora = (d: string) =>
  new Date(d).toLocaleString('pt-BR', { day: '2-digit', month: 'short', hour: '2-digit', minute: '2-digit' })

// Linha de pedido no mesmo formato, venha do tabelão ou das tabelas normalizadas.
export interface PedidoLinha { id: number; cliente: string; email: string; itens: string; status: string; valor: number; data: string }

export const SELECT_VIBE = 'id, status, valor_total, criado_em, cliente_nome, cliente_email, itens_texto'
export const SELECT_PRO = 'id, status, valor_total, criado_em, clientes!inner(nome, email), itens_pedido(quantidade, produtos(nome))'

export function paraLinha(p: any): PedidoLinha {
  return {
    id: p.id,
    cliente: p.cliente_nome ?? p.clientes?.nome,
    email: p.cliente_email ?? p.clientes?.email,
    itens: p.itens_texto ?? (p.itens_pedido ?? []).map((i: any) => `${i.produtos?.nome} (${i.quantidade}x)`).join(', '),
    status: p.status,
    valor: Number(p.valor_total),
    data: p.criado_em,
  }
}

export const COR_STATUS: Record<string, string> = {
  pago: 'bg-emerald-500/10 text-emerald-300 ring-emerald-500/20',
  pendente: 'bg-amber-500/10 text-amber-300 ring-amber-500/20',
  cancelado: 'bg-zinc-500/10 text-zinc-400 ring-zinc-500/20',
}
