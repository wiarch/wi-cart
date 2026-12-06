import { Plus } from 'lucide-react'
import { useMemo, useState } from 'react'
import { AppHeader } from '../components/AppHeader'
import { BottomSheet } from '../components/BottomSheet'
import { RateSheet } from '../components/RateSheet'
import { useLiveQuery } from '../hooks/useLiveQuery'
import { useRates } from '../hooks/useRates'
import { formatBs, formatUsd, itemCost } from '../lib/money'
import {
  addBudgetMovement,
  deleteBudgetMovement,
  getActiveLists,
  getAllItems,
  getAllStoreBudgets,
  getBudgetMovements,
  getPurchaseHistories,
  getStores,
  setStoreBudget,
  sumStoreBudgets,
} from '../services/repo'

function inThisMonth(iso: unknown): boolean {
  if (!iso) return false
  const d = new Date(String(iso))
  if (Number.isNaN(d.getTime())) return false
  const now = new Date()
  return d.getFullYear() === now.getFullYear() && d.getMonth() === now.getMonth()
}

function MoneyPair({ usd, bold }: { usd: number; bold?: boolean }) {
  const { toBs } = useRates()
  const bs = toBs(usd)
  return (
    <div className="text-right">
      <p className={bold ? 'font-bold text-forest' : 'font-semibold text-forest'}>
        {formatUsd(usd)}
      </p>
      <p className="text-xs text-forest-muted">{bs != null ? formatBs(bs) : '— Bs'}</p>
    </div>
  )
}

export function BudgetPage() {
  const { rate, toBs } = useRates()
  const [rateOpen, setRateOpen] = useState(false)
  const [moveOpen, setMoveOpen] = useState(false)
  const [storeOpen, setStoreOpen] = useState(false)
  const [editStoreId, setEditStoreId] = useState<string | null>(null)
  const [title, setTitle] = useState('')
  const [amount, setAmount] = useState('')
  const [storeBudgetInput, setStoreBudgetInput] = useState('')
  const [busy, setBusy] = useState(false)
  const [tick, setTick] = useState(0)

  const stores = useLiveQuery(() => getStores(), [tick]) ?? []
  const lists = useLiveQuery(() => getActiveLists(), []) ?? []
  const items = useLiveQuery(() => getAllItems(), []) ?? []
  const history = useLiveQuery(() => getPurchaseHistories(), []) ?? []
  const movements = useLiveQuery(() => getBudgetMovements(), [tick]) ?? []

  const storeIds = stores.map((s) => s.id)
  const budgets = getAllStoreBudgets(storeIds)
  const budgetTotal = sumStoreBudgets(storeIds)

  const spent = useMemo(
    () =>
      history
        .filter((h) => inThisMonth(h.purchased_at) && h.shopping_list_id != null)
        .reduce((a, h) => a + Number(h.total ?? 0), 0),
    [history],
  )

  const extras = useMemo(
    () =>
      movements
        .filter((m) => inThisMonth(m.createdAt))
        .reduce((a, m) => a + m.amountUsd, 0),
    [movements],
  )

  const inCart = useMemo(() => {
    const activeIds = new Set(lists.map((l) => l.id))
    return items
      .filter((i) => i.status === 'in_cart' && activeIds.has(String(i.shopping_list_id)))
      .reduce((a, i) => a + itemCost(i), 0)
  }, [items, lists])

  const totalGasto = spent + extras + inCart
  const available = budgetTotal - spent - extras - inCart
  const progress =
    budgetTotal > 0 ? Math.min(1, Math.max(0, totalGasto / budgetTotal)) : 0

  const monthPurchases = useMemo(
    () =>
      history
        .filter((h) => inThisMonth(h.purchased_at))
        .sort((a, b) =>
          String(b.purchased_at ?? '').localeCompare(String(a.purchased_at ?? '')),
        ),
    [history],
  )

  const monthMoves = useMemo(
    () => movements.filter((m) => inThisMonth(m.createdAt)),
    [movements],
  )

  async function saveMove() {
    const v = Number(amount)
    if (!title.trim() || !Number.isFinite(v)) return
    setBusy(true)
    try {
      await addBudgetMovement(title, v)
      setTitle('')
      setAmount('')
      setMoveOpen(false)
      setTick((n) => n + 1)
    } finally {
      setBusy(false)
    }
  }

  function openStoreBudget(storeId: string) {
    setEditStoreId(storeId)
    const cur = budgets[storeId]
    setStoreBudgetInput(cur != null ? String(cur) : '')
    setStoreOpen(true)
  }

  function saveStoreBudget() {
    if (!editStoreId) return
    const v = storeBudgetInput.trim() === '' ? null : Number(storeBudgetInput)
    setStoreBudget(
      editStoreId,
      v != null && Number.isFinite(v) && v > 0 ? v : null,
    )
    setStoreOpen(false)
    setTick((n) => n + 1)
  }

  const availBs = toBs(available)

  return (
    <div className="relative flex min-h-0 flex-1 flex-col">
      <AppHeader
        title="Presupuesto"
        showCloud={false}
        showEditRate
        onEditRate={() => setRateOpen(true)}
      />

      <div className="min-h-0 flex-1 overflow-y-auto px-4 pb-8">
        {/* Hero Disponible */}
        <div className="relative mt-1 rounded-2xl bg-forest px-[18px] pb-4 pt-4 shadow-[0_6px_16px_rgba(36,75,60,0.28)]">
          <button
            type="button"
            onClick={() => setRateOpen(true)}
            className="absolute right-3 top-3 rounded-full bg-white/14 px-2.5 py-1 text-[11px] font-semibold text-white/90"
          >
            Tasa: {rate != null ? `${formatBs(rate).replace(' Bs', '')} Bs` : '—'} ✎
          </button>
          <p className="text-[13px] font-semibold text-white/80">Disponible</p>
          <p className="mt-1.5 text-[28px] font-extrabold leading-none tracking-tight text-white">
            {formatUsd(available)}
          </p>
          <p className="mt-1 text-sm font-medium text-white/70">
            {availBs != null ? formatBs(availBs) : '— Bs'}
          </p>
          <div className="mt-4 h-2 overflow-hidden rounded-full bg-white/20">
            <div
              className="h-full rounded-full bg-white/90 transition-all"
              style={{ width: `${progress * 100}%` }}
            />
          </div>
          <div className="mt-2 flex justify-between text-[11px] font-medium text-white/75">
            <span>Gastado: {formatUsd(totalGasto)}</span>
            <span>Presupuesto total: {formatUsd(budgetTotal)}</span>
          </div>
        </div>

        {/* Desglose del mes */}
        <div className="mt-4 rounded-2xl bg-card p-4 shadow-sm ring-1 ring-forest/5">
          <h2 className="mb-3 font-semibold text-forest">Desglose del mes</h2>

          <div className="border-b border-forest/8 pb-3">
            <p className="text-sm font-medium text-forest">Presupuesto por tienda</p>
            {stores.length === 0 ? (
              <p className="mt-2 text-sm text-forest-muted">Sin tiendas</p>
            ) : (
              <ul className="mt-2 flex flex-col gap-2">
                {stores.map((s) => {
                  const b = budgets[s.id] ?? 0
                  return (
                    <li key={s.id} className="flex items-center justify-between gap-2">
                      <button
                        type="button"
                        className="text-left text-sm text-forest-muted underline-offset-2 hover:underline"
                        onClick={() => openStoreBudget(s.id)}
                      >
                        {String(s.name)}
                      </button>
                      <MoneyPair usd={b} />
                    </li>
                  )
                })}
              </ul>
            )}
          </div>

          <div className="flex items-center justify-between border-b border-forest/8 py-3">
            <p className="text-sm text-forest">Movimientos extra</p>
            <MoneyPair usd={extras} />
          </div>
          <div className="flex items-center justify-between border-b border-forest/8 py-3">
            <p className="text-sm text-forest">En carrito (listas activas)</p>
            <MoneyPair usd={inCart} />
          </div>
          <div className="flex items-center justify-between pt-3">
            <p className="text-sm font-bold text-forest">Total gastado</p>
            <MoneyPair usd={totalGasto} bold />
          </div>
        </div>

        {/* Movimientos adicionales */}
        <div className="mt-4 rounded-2xl bg-card p-4 shadow-sm ring-1 ring-forest/5">
          <div className="mb-3 flex items-center justify-between">
            <h2 className="font-semibold text-forest">Movimientos adicionales</h2>
            <button
              type="button"
              onClick={() => {
                setTitle('')
                setAmount('')
                setMoveOpen(true)
              }}
              className="flex items-center gap-1 rounded-full bg-field px-3 py-1.5 text-sm font-semibold text-forest"
            >
              <Plus size={16} /> Agregar
            </button>
          </div>
          {monthMoves.length === 0 ? (
            <p className="text-sm text-forest-muted">Sin movimientos este mes</p>
          ) : (
            <ul className="flex flex-col gap-2">
              {monthMoves.map((m) => (
                <li
                  key={m.id}
                  className="flex items-center justify-between gap-2 rounded-xl bg-field/60 px-3 py-2"
                >
                  <div className="min-w-0">
                    <p className="truncate font-medium text-forest">{m.title}</p>
                    <p className="text-xs text-forest-muted">
                      {new Date(m.createdAt).toLocaleDateString()}
                    </p>
                  </div>
                  <div className="flex items-center gap-2">
                    <MoneyPair usd={m.amountUsd} />
                    <button
                      type="button"
                      className="text-xs font-semibold text-danger"
                      onClick={() =>
                        void deleteBudgetMovement(m.id).then(() =>
                          setTick((n) => n + 1),
                        )
                      }
                    >
                      ✕
                    </button>
                  </div>
                </li>
              ))}
            </ul>
          )}
        </div>

        {/* Compras del mes */}
        <div className="mt-4 rounded-2xl bg-card p-4 shadow-sm ring-1 ring-forest/5">
          <h2 className="mb-3 font-semibold text-forest">Compras de este mes</h2>
          {monthPurchases.length === 0 ? (
            <p className="text-sm text-forest-muted">Sin compras este mes</p>
          ) : (
            <ul className="flex flex-col gap-2">
              {monthPurchases.map((h) => (
                <li
                  key={h.id}
                  className="flex items-center justify-between gap-2 rounded-xl bg-field/60 px-3 py-2"
                >
                  <div className="min-w-0">
                    <p className="truncate font-medium text-forest">
                      {h.store_location
                        ? String(h.store_location)
                        : 'Compra'}
                    </p>
                    <p className="text-xs text-forest-muted">
                      {h.purchased_at
                        ? new Date(String(h.purchased_at)).toLocaleDateString()
                        : '—'}
                      {!h.shopping_list_id ? ' · snapshot' : ''}
                    </p>
                  </div>
                  <MoneyPair usd={Number(h.total ?? 0)} />
                </li>
              ))}
            </ul>
          )}
        </div>
      </div>

      <RateSheet open={rateOpen} onClose={() => setRateOpen(false)} />

      <BottomSheet
        open={moveOpen}
        onClose={() => setMoveOpen(false)}
        title="Movimiento extra"
        subtitle="Gasto adicional del mes (local)"
      >
        <div className="flex flex-col gap-3 pb-2">
          <input
            placeholder="Concepto"
            value={title}
            onChange={(e) => setTitle(e.target.value)}
            className="w-full rounded-2xl bg-field px-4 py-3 text-forest outline-none ring-1 ring-forest/10"
          />
          <input
            type="number"
            step="any"
            placeholder="Monto USD"
            value={amount}
            onChange={(e) => setAmount(e.target.value)}
            className="w-full rounded-2xl bg-field px-4 py-3 text-forest outline-none ring-1 ring-forest/10"
          />
          <button
            type="button"
            disabled={busy || !title.trim() || !amount.trim()}
            onClick={() => void saveMove()}
            className="rounded-full bg-forest py-3.5 font-semibold text-mint disabled:opacity-50"
          >
            Guardar
          </button>
        </div>
      </BottomSheet>

      <BottomSheet
        open={storeOpen}
        onClose={() => setStoreOpen(false)}
        title="Presupuesto de tienda"
        subtitle="USD para esta tienda"
      >
        <div className="flex flex-col gap-3 pb-2">
          <input
            type="number"
            step="any"
            min={0}
            placeholder="Presupuesto USD"
            value={storeBudgetInput}
            onChange={(e) => setStoreBudgetInput(e.target.value)}
            className="w-full rounded-2xl bg-field px-4 py-3 text-forest outline-none ring-1 ring-forest/10"
          />
          <button
            type="button"
            onClick={saveStoreBudget}
            className="rounded-full bg-forest py-3.5 font-semibold text-mint"
          >
            Guardar
          </button>
        </div>
      </BottomSheet>
    </div>
  )
}
