const KEY = 'wicart_rates_v1'

type RatesState = {
  usdOfficial: number | null
  usdManual: number | null
  eurOfficial: number | null
  effectiveDate: string | null
  fetchedAt: string | null
}

type Listener = () => void

const listeners = new Set<Listener>()

function load(): RatesState {
  try {
    const raw = localStorage.getItem(KEY)
    if (raw) return JSON.parse(raw) as RatesState
  } catch {
    /* ignore */
  }
  return {
    usdOfficial: null,
    usdManual: null,
    eurOfficial: null,
    effectiveDate: null,
    fetchedAt: null,
  }
}

let state = load()

function save() {
  localStorage.setItem(KEY, JSON.stringify(state))
  listeners.forEach((l) => l())
}

export function subscribeRates(listener: Listener): () => void {
  listeners.add(listener)
  return () => {
    listeners.delete(listener)
  }
}

export function getRates() {
  return state
}

export function usdToBs(): number | null {
  const v = state.usdManual ?? state.usdOfficial
  return v != null && v > 0 ? v : null
}

export function toBs(usd: number): number | null {
  const r = usdToBs()
  return r == null ? null : usd * r
}

export function toEur(usd: number): number | null {
  const usdBs = usdToBs()
  const eur = state.eurOfficial
  if (usdBs == null || eur == null || eur <= 0) return null
  return (usd * usdBs) / eur
}

export function setManualUsd(rate: number | null) {
  state = { ...state, usdManual: rate }
  save()
}

export async function refreshRates(): Promise<void> {
  const res = await fetch('https://bcv.today/api/v1/rate.json')
  if (!res.ok) throw new Error(`BCV HTTP ${res.status}`)
  const data = (await res.json()) as Record<string, unknown>
  const usd = Number(data.USD ?? data.usd)
  const eur = Number(data.EUR ?? data.eur)
  state = {
    ...state,
    usdOfficial: Number.isFinite(usd) ? usd : state.usdOfficial,
    eurOfficial: Number.isFinite(eur) ? eur : state.eurOfficial,
    effectiveDate: String(data.effective_date ?? data.date ?? '') || null,
    fetchedAt: new Date().toISOString(),
  }
  save()
}

/** Hook-friendly snapshot. */
export function useRatesSnapshot() {
  return {
    rate: usdToBs(),
    toBs,
    refresh: refreshRates,
    state,
  }
}
