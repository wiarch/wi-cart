import { ChevronRight, Receipt } from 'lucide-react'
import { useMemo, useState } from 'react'
import { useNavigate } from 'react-router-dom'
import { AppHeader } from '../components/AppHeader'
import { useLiveQuery } from '../hooks/useLiveQuery'
import { useRates } from '../hooks/useRates'
import {
  formatBs,
  formatDateTime,
  formatUsd,
  monthYearLabel,
  pluralize,
} from '../lib/money'
import type { SyncRow } from '../db/schema'
import {
  getPurchaseHistories,
  sessionKey,
  storeTitle,
} from '../services/repo'

type DateFilter = 'all' | 'today' | 'month' | 'day'

export type HistoryGroup = {
  key: string
  store: string
  purchasedAt: string
  histories: SyncRow[]
  total: number
}

function buildGroups(rows: SyncRow[]): HistoryGroup[] {
  const map = new Map<string, HistoryGroup>()
  for (const h of rows) {
    const key = sessionKey(h)
    const g = map.get(key)
    if (!g) {
      map.set(key, {
        key,
        store: storeTitle(h),
        purchasedAt: String(h.purchased_at ?? ''),
        histories: [h],
        total: Number(h.total ?? 0),
      })
    } else {
      g.histories.push(h)
      g.total += Number(h.total ?? 0)
    }
  }
  for (const g of map.values()) {
    g.histories.sort((a, b) => String(a.id).localeCompare(String(b.id)))
  }
  return [...map.values()].sort((a, b) =>
    String(b.purchasedAt).localeCompare(String(a.purchasedAt)),
  )
}

export function HistoryPage() {
  const nav = useNavigate()
  const { toBs } = useRates()
  const rows = useLiveQuery(() => getPurchaseHistories(), []) ?? []
  const [store, setStore] = useState<string>('')
  const [dateFilter, setDateFilter] = useState<DateFilter>('all')
  const [pickedDay, setPickedDay] = useState(() =>
    new Date().toISOString().slice(0, 10),
  )

  const stores = useMemo(() => {
    const set = new Set(rows.map(storeTitle))
    return [...set].sort((a, b) => a.localeCompare(b, 'es'))
  }, [rows])

  const filtered = useMemo(() => {
    const now = new Date()
    return rows.filter((h) => {
      if (store && storeTitle(h) !== store) return false
      const d = new Date(String(h.purchased_at ?? ''))
      if (Number.isNaN(d.getTime())) return dateFilter === 'all'
      const local = d
      if (dateFilter === 'today') {
        return (
          local.getFullYear() === now.getFullYear() &&
          local.getMonth() === now.getMonth() &&
          local.getDate() === now.getDate()
        )
      }
      if (dateFilter === 'month') {
        return (
          local.getFullYear() === now.getFullYear() &&
          local.getMonth() === now.getMonth()
        )
      }
      if (dateFilter === 'day') {
        const p = new Date(pickedDay + 'T12:00:00')
        return (
          local.getFullYear() === p.getFullYear() &&
          local.getMonth() === p.getMonth() &&
          local.getDate() === p.getDate()
        )
      }
      return true
    })
  }, [rows, store, dateFilter, pickedDay])

  const groups = useMemo(() => buildGroups(filtered), [filtered])

  const byMonth = useMemo(() => {
    const map = new Map<string, HistoryGroup[]>()
    for (const g of groups) {
      const d = new Date(g.purchasedAt)
      const key = Number.isNaN(d.getTime())
        ? '0000-00'
        : `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}`
      const list = map.get(key) ?? []
      list.push(g)
      map.set(key, list)
    }
    return [...map.entries()].sort((a, b) => b[0].localeCompare(a[0]))
  }, [groups])

  return (
    <div className="flex min-h-0 flex-1 flex-col">
      <AppHeader title="Historial" />
      <div className="flex gap-2 px-4 pb-2">
        <select
          value={store}
          onChange={(e) => setStore(e.target.value)}
          className="flex-1 rounded-2xl bg-card px-3 py-2.5 text-sm text-forest outline-none ring-1 ring-forest/10"
        >
          <option value="">Tienda: todas</option>
          {stores.map((s) => (
            <option key={s} value={s}>
              {s}
            </option>
          ))}
        </select>
        <select
          value={dateFilter}
          onChange={(e) => setDateFilter(e.target.value as DateFilter)}
          className="flex-1 rounded-2xl bg-card px-3 py-2.5 text-sm text-forest outline-none ring-1 ring-forest/10"
        >
          <option value="all">Fecha: todas</option>
          <option value="today">Hoy</option>
          <option value="month">Este mes</option>
          <option value="day">Día…</option>
        </select>
      </div>
      {dateFilter === 'day' ? (
        <div className="px-4 pb-2">
          <input
            type="date"
            value={pickedDay}
            onChange={(e) => setPickedDay(e.target.value)}
            className="w-full rounded-2xl bg-card px-3 py-2 text-sm text-forest outline-none ring-1 ring-forest/10"
          />
        </div>
      ) : null}

      <div className="min-h-0 flex-1 overflow-y-auto px-4 pb-6">
        {byMonth.length === 0 ? (
          <p className="mt-10 text-center text-sm text-forest-muted">
            Sin compras registradas
          </p>
        ) : (
          byMonth.map(([key, monthGroups]) => {
            const sample = new Date(monthGroups[0]?.purchasedAt ?? '')
            const label = Number.isNaN(sample.getTime())
              ? key
              : monthYearLabel(sample)
            return (
              <section key={key} className="mb-5">
                <div className="mb-2 flex items-baseline justify-between">
                  <h2 className="font-semibold text-forest">{label}</h2>
                  <span className="text-sm text-forest-muted">
                    {pluralize(monthGroups.length, 'compra', 'compras')}
                  </span>
                </div>
                <div className="grid grid-cols-2 gap-2.5">
                  {monthGroups.map((g) => {
                    const bs = toBs(g.total)
                    return (
                      <button
                        key={g.key}
                        type="button"
                        onClick={() =>
                          nav(`/historial/sesion/${encodeURIComponent(g.key)}`)
                        }
                        className="flex flex-col rounded-2xl bg-card p-3 text-left shadow-sm ring-1 ring-forest/5"
                      >
                        <div className="flex items-start gap-2">
                          <div className="flex h-9 w-9 shrink-0 items-center justify-center rounded-xl bg-field text-forest">
                            <Receipt size={18} />
                          </div>
                          <div className="min-w-0 flex-1">
                            <p className="truncate text-sm font-bold text-forest">
                              {g.store}
                            </p>
                            <p className="text-[11px] text-forest-muted">
                              {formatDateTime(g.purchasedAt)}
                            </p>
                          </div>
                        </div>
                        <div className="mt-3 flex items-end justify-between">
                          <div>
                            <p className="text-sm font-semibold text-forest">
                              {formatUsd(g.total)}
                            </p>
                            <p className="text-[11px] text-forest-muted">
                              {bs != null ? formatBs(bs) : '— Bs'}
                            </p>
                          </div>
                          <ChevronRight size={18} className="text-forest-muted" />
                        </div>
                      </button>
                    )
                  })}
                </div>
              </section>
            )
          })
        )}
      </div>
    </div>
  )
}
