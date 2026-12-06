import { ChevronRight, ListOrdered } from 'lucide-react'
import { useMemo } from 'react'
import { useNavigate, useParams } from 'react-router-dom'
import { AppHeader } from '../components/AppHeader'
import { useLiveQuery } from '../hooks/useLiveQuery'
import { useRates } from '../hooks/useRates'
import { formatBs, formatDateTime, formatUsd, pluralize } from '../lib/money'
import {
  getHistoryItems,
  getList,
  getPurchaseHistories,
  sessionKey,
  storeTitle,
} from '../services/repo'

export function HistoryDetailPage() {
  const { sessionKey: rawKey = '' } = useParams()
  const key = decodeURIComponent(rawKey)
  const nav = useNavigate()
  const { toBs } = useRates()
  const rows = useLiveQuery(() => getPurchaseHistories(), []) ?? []

  const group = useMemo(() => {
    const histories = rows
      .filter((h) => sessionKey(h) === key)
      .sort((a, b) => String(a.id).localeCompare(String(b.id)))
    if (!histories.length) return null
    const total = histories.reduce((a, h) => a + Number(h.total ?? 0), 0)
    const first = histories[0]
    return {
      store: storeTitle(first),
      purchasedAt: String(first.purchased_at ?? ''),
      histories,
      total,
      budget:
        first.budget_usd != null ? Number(first.budget_usd) : null,
      spent:
        first.session_spent_usd != null
          ? Number(first.session_spent_usd)
          : total,
    }
  }, [rows, key])

  const listsMeta = useLiveQuery(async () => {
    if (!group) return []
    const out: Array<{
      historyId: string
      title: string
      count: number
      total: number
    }> = []
    for (const h of group.histories) {
      const items = await getHistoryItems(h.id)
      let title = 'Lista'
      if (h.shopping_list_id) {
        const l = await getList(String(h.shopping_list_id))
        title = l ? String(l.name) : 'Lista'
      } else {
        title = 'Movimientos'
      }
      out.push({
        historyId: h.id,
        title,
        count: items.length,
        total: Number(h.total ?? 0),
      })
    }
    return out
  }, [group?.histories.map((h) => h.id).join(',')])

  if (!group) {
    return (
      <div className="flex flex-1 flex-col">
        <AppHeader title="Compra" backTo="/historial" showCloud={false} />
        <p className="p-6 text-center text-sm text-forest-muted">
          Compra no encontrada
        </p>
      </div>
    )
  }

  const diff =
    group.budget != null ? group.budget - group.spent : null
  const spentBs = toBs(group.spent)

  return (
    <div className="flex min-h-0 flex-1 flex-col">
      <header className="relative flex shrink-0 flex-col items-center bg-mint px-3 pb-3 pt-[max(12px,env(safe-area-inset-top))]">
        <div className="flex w-full items-center">
          <button
            type="button"
            onClick={() => nav('/historial')}
            className="flex h-10 w-10 items-center justify-center rounded-full text-forest"
            aria-label="Volver"
          >
            ←
          </button>
          <h1 className="min-w-0 flex-1 truncate text-center text-lg font-semibold text-forest">
            {group.store}
          </h1>
          <div className="w-10" />
        </div>
        <p className="text-xs text-forest-muted">
          {formatDateTime(group.purchasedAt)}
        </p>
      </header>

      <div className="min-h-0 flex-1 overflow-y-auto px-4 pb-8">
        <div className="relative rounded-2xl bg-forest px-4 pb-4 pt-4 text-white shadow-[0_6px_16px_rgba(36,75,60,0.28)]">
          {group.budget != null ? (
            <span className="absolute right-3 top-3 rounded-full bg-white/14 px-2.5 py-1 text-[11px] font-semibold text-white/90">
              Presupuesto: {formatUsd(group.budget)}
            </span>
          ) : (
            <span className="absolute right-3 top-3 rounded-full bg-white/14 px-2.5 py-1 text-[11px] font-semibold text-white/90">
              Presupuesto: —
            </span>
          )}
          <p className="text-[13px] font-semibold text-white/80">Total gastado</p>
          <p className="mt-1 text-[28px] font-extrabold leading-none">
            {formatUsd(group.spent)}
          </p>
          <p className="mt-1 text-sm text-white/70">
            {spentBs != null ? formatBs(spentBs) : '— Bs'}
          </p>
          <div className="mt-4 flex justify-between text-xs text-white/75">
            <span>Gasto aprox: {formatUsd(group.total)}</span>
            <span>
              Diferencia:{' '}
              {diff == null
                ? '—'
                : `${diff >= 0 ? '+' : '−'}${formatUsd(Math.abs(diff))}`}
            </span>
          </div>
        </div>

        <h2 className="mb-2 mt-5 font-semibold text-forest">
          Listas de esta compra
        </h2>
        <ul className="flex flex-col gap-2">
          {(listsMeta ?? []).map((l) => (
            <li key={l.historyId}>
              <button
                type="button"
                onClick={() => nav(`/historial/ticket/${l.historyId}`)}
                className="flex w-full items-center gap-3 rounded-2xl bg-card px-4 py-3 text-left shadow-sm ring-1 ring-forest/5"
              >
                <div className="flex h-10 w-10 items-center justify-center rounded-xl bg-field text-forest">
                  <ListOrdered size={18} />
                </div>
                <div className="min-w-0 flex-1">
                  <p className="truncate font-semibold text-forest">{l.title}</p>
                  <p className="text-xs text-forest-muted">
                    {pluralize(l.count, 'artículo', 'artículos')} ·{' '}
                    {formatUsd(l.total)}
                  </p>
                </div>
                <ChevronRight size={18} className="text-forest-muted" />
              </button>
            </li>
          ))}
        </ul>
      </div>
    </div>
  )
}
