/** Match mobile quantity_math + spend_math. */

export function baseFactor(abbr?: string | null): number {
  if (abbr === 'g' || abbr === 'ml') return 0.001
  return 1
}

export function lineTotal(qty: number, unitAbbr: string | null | undefined, unitPrice: number) {
  return qty * baseFactor(unitAbbr) * unitPrice
}

export function itemCost(i: Record<string, unknown>): number {
  const qty =
    i.status === 'in_cart'
      ? Number(i.qty_bought ?? i.qty_planned ?? 1)
      : Number(i.qty_planned ?? 1)
  const abbr = i.unit_abbr
  return lineTotal(
    qty,
    abbr == null ? null : String(abbr),
    Number(i.unit_price ?? 0),
  )
}

export function listTotals(
  items: Iterable<Record<string, unknown>>,
): { total: number; cart: number } {
  let total = 0
  let cart = 0
  for (const i of items) {
    const c = itemCost(i)
    total += c
    if (i.status === 'in_cart') cart += c
  }
  return { total, cart }
}

export function formatUsd(amount: number): string {
  return new Intl.NumberFormat('en-US', {
    style: 'currency',
    currency: 'USD',
  }).format(amount)
}

/** es-VE style: `1.234,56 Bs` */
export function formatBs(amount: number): string {
  const n = new Intl.NumberFormat('es-VE', {
    minimumFractionDigits: 2,
    maximumFractionDigits: 2,
  }).format(amount)
  return `${n} Bs`
}

export function pluralize(n: number, one: string, many: string) {
  return n === 1 ? `${n} ${one}` : `${n} ${many}`
}

export function formatEur(amount: number): string {
  return new Intl.NumberFormat('de-DE', {
    style: 'currency',
    currency: 'EUR',
  }).format(amount)
}

export function qtyLabel(qty: number): string {
  return Number.isInteger(qty) ? String(qty) : qty.toFixed(1).replace('.', ',')
}

const MONTHS = [
  'Enero',
  'Febrero',
  'Marzo',
  'Abril',
  'Mayo',
  'Junio',
  'Julio',
  'Agosto',
  'Septiembre',
  'Octubre',
  'Noviembre',
  'Diciembre',
]

export function monthYearLabel(d: Date): string {
  return `${MONTHS[d.getMonth()]} ${d.getFullYear()}`
}

export function formatDateTime(iso: string): string {
  const d = new Date(iso)
  if (Number.isNaN(d.getTime())) return '—'
  return d.toLocaleString('es-VE', {
    day: '2-digit',
    month: '2-digit',
    year: 'numeric',
    hour: 'numeric',
    minute: '2-digit',
  })
}
