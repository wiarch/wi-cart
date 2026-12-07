import { Printer, RotateCcw } from 'lucide-react'
import { useNavigate, useParams } from 'react-router-dom'
import { useLiveQuery } from '../hooks/useLiveQuery'
import { useRates } from '../hooks/useRates'
import {
  formatBs,
  formatDateTime,
  formatEur,
  formatUsd,
  lineTotal,
  qtyLabel,
} from '../lib/money'
import {
  getHistoryItems,
  getList,
  getPurchaseHistories,
  reuseHistory,
  storeTitle,
} from '../services/repo'

export function TicketPage() {
  const { historyId = '' } = useParams()
  const nav = useNavigate()
  const { toBs, toEur, rate, showTicketBs, showEur } = useRates()
  const history = useLiveQuery(async () => {
    const all = await getPurchaseHistories()
    return all.find((h) => h.id === historyId)
  }, [historyId])
  const items = useLiveQuery(() => getHistoryItems(historyId), [historyId]) ?? []
  const listTitle = useLiveQuery(async () => {
    if (!history?.shopping_list_id) return null
    const l = await getList(String(history.shopping_list_id))
    return l ? String(l.name) : null
  }, [history?.shopping_list_id])

  if (history === null) {
    return (
      <div className="flex flex-1 items-center justify-center bg-mint">
        <div className="h-8 w-8 animate-spin rounded-full border-2 border-forest border-t-transparent" />
      </div>
    )
  }

  if (history === undefined) {
    return (
      <div className="flex flex-1 flex-col bg-mint p-6">
        <p className="text-center text-sm text-forest-muted">
          Ticket no encontrado
        </p>
      </div>
    )
  }

  const store = storeTitle(history)
  const heading = listTitle ?? store
  const total = Number(history.total ?? 0)
  const totalBs = toBs(total)
  const totalEur = showEur ? toEur(total) : null

  async function onReuse() {
    const list = await reuseHistory(historyId)
    if (list.store_id) {
      nav(`/tiendas/${String(list.store_id)}/listas/${list.id}`, { replace: true })
    } else {
      nav('/', { replace: true })
    }
  }

  function onPrint() {
    window.print()
  }

  return (
    <div className="relative flex min-h-0 flex-1 flex-col bg-mint">
      <header className="flex shrink-0 items-center gap-1 px-3 pb-2 pt-[max(12px,env(safe-area-inset-top))] print:hidden">
        <button
          type="button"
          onClick={() => nav(-1)}
          className="flex h-10 w-10 items-center justify-center rounded-full text-forest"
        >
          ←
        </button>
        <h1 className="min-w-0 flex-1 truncate text-lg font-semibold text-forest">
          Ticket
        </h1>
        <button
          type="button"
          onClick={onPrint}
          className="flex h-10 w-10 items-center justify-center rounded-full text-forest"
          title="Imprimir / PDF"
        >
          <Printer size={20} />
        </button>
        <button
          type="button"
          onClick={() => void onReuse()}
          className="flex h-10 w-10 items-center justify-center rounded-full text-forest"
          title="Reutilizar lista"
        >
          <RotateCcw size={20} />
        </button>
      </header>

      <div className="min-h-0 flex-1 overflow-y-auto px-4 pb-28">
        <article
          id="ticket-print"
          className="mx-auto max-w-md rounded-2xl bg-card px-4 pb-6 pt-5 shadow-sm ring-1 ring-forest/8"
        >
          <div className="text-center">
            <p className="text-lg font-bold text-forest">{heading}</p>
            <p className="mt-1 text-xs text-forest-muted">
              {listTitle && listTitle !== store ? `${store} · ` : ''}
              {formatDateTime(String(history.purchased_at ?? ''))}
            </p>
            {showTicketBs && rate != null ? (
              <p className="mt-1 text-[11px] text-forest-muted">
                Tasa BCV: 1 USD = {formatBs(rate)}
              </p>
            ) : null}
          </div>

          <div className="my-4 border-t border-dashed border-forest/25" />

          <div className="grid grid-cols-[1fr_auto_auto_auto] gap-x-2 gap-y-2 text-[11px] font-semibold text-forest-muted">
            <span>Artículo</span>
            <span className="text-right">Cant.</span>
            <span className="text-right">P. unit</span>
            <span className="text-right">Total</span>
          </div>
          <div className="mt-2 flex flex-col gap-2">
            {items.map((i) => {
              const qty = Number(i.quantity ?? 1)
              const price = Number(i.unit_price ?? 0)
              const line =
                i.line_total != null
                  ? Number(i.line_total)
                  : lineTotal(qty, i.unit_abbr as string | null, price)
              return (
                <div
                  key={i.id}
                  className="grid grid-cols-[1fr_auto_auto_auto] gap-x-2 text-sm text-forest"
                >
                  <span className="min-w-0 truncate font-medium">
                    {String(i.name)}
                  </span>
                  <span className="text-right text-forest-muted">
                    {qtyLabel(qty)} {String(i.unit_abbr ?? 'un')}
                  </span>
                  <span className="text-right text-forest-muted">
                    {formatUsd(price)}
                  </span>
                  <span className="text-right font-semibold">{formatUsd(line)}</span>
                </div>
              )
            })}
          </div>

          <div className="my-4 border-t border-dashed border-forest/25" />

          <div className="rounded-xl bg-field px-3 py-3">
            <p className="text-xs font-semibold text-forest-muted">Importe total</p>
            <p className="text-xl font-extrabold text-forest">{formatUsd(total)}</p>
            {showTicketBs && totalBs != null ? (
              <p className="text-sm text-forest-muted">{formatBs(totalBs)}</p>
            ) : null}
            {totalEur != null ? (
              <p className="text-sm text-forest-muted">≈ {formatEur(totalEur)}</p>
            ) : null}
          </div>

          <div
            className="mt-5 h-3 w-full"
            style={{
              background:
                'radial-gradient(circle at 8px 0, transparent 7px, #fff 8px) repeat-x',
              backgroundSize: '16px 16px',
              transform: 'rotate(180deg)',
            }}
          />
        </article>
      </div>

      <div
        className="absolute inset-x-0 bottom-0 z-20 px-4 pt-2 print:hidden"
        style={{ paddingBottom: 'max(12px, env(safe-area-inset-bottom))' }}
      >
        <button
          type="button"
          onClick={onPrint}
          className="w-full rounded-full bg-forest py-3.5 font-semibold text-mint shadow-lg"
        >
          Compartir / Exportar PDF
        </button>
      </div>

      <style>{`
        @media print {
          body * { visibility: hidden !important; }
          #ticket-print, #ticket-print * { visibility: visible !important; }
          #ticket-print {
            position: absolute;
            left: 0; top: 0; width: 100%;
            box-shadow: none !important;
            border: none !important;
          }
        }
      `}</style>
    </div>
  )
}
