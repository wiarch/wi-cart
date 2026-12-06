import { Check, Plus, ShoppingCart } from 'lucide-react'
import { useMemo, useState } from 'react'
import { useNavigate, useParams } from 'react-router-dom'
import { AppHeader } from '../components/AppHeader'
import { BottomSheet } from '../components/BottomSheet'
import { useLiveQuery } from '../hooks/useLiveQuery'
import { useRates } from '../hooks/useRates'
import { formatBs, formatUsd, itemCost, listTotals } from '../lib/money'
import {
  addItem,
  clearCart,
  finalizePurchase,
  getItemsForList,
  getList,
  getProducts,
  setItemStatus,
  updateItem,
} from '../services/repo'

export function ListDetailPage() {
  const { storeId = '', listId = '' } = useParams()
  const nav = useNavigate()
  const { toBs } = useRates()
  const list = useLiveQuery(() => getList(listId), [listId])
  const items = useLiveQuery(() => getItemsForList(listId), [listId]) ?? []
  const products = useLiveQuery(() => getProducts(), []) ?? []

  const [addOpen, setAddOpen] = useState(false)
  const [name, setName] = useState('')
  const [price, setPrice] = useState('')
  const [qty, setQty] = useState('1')
  const [toCart, setToCart] = useState(false)
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const [productQ, setProductQ] = useState('')

  const pending = useMemo(
    () => items.filter((i) => i.status !== 'in_cart'),
    [items],
  )
  const cart = useMemo(
    () => items.filter((i) => i.status === 'in_cart'),
    [items],
  )
  const totals = useMemo(() => listTotals(items), [items])

  const productHits = useMemo(() => {
    const q = productQ.trim().toLowerCase()
    if (q.length < 1) return products.slice(0, 8)
    return products
      .filter((p) => String(p.name).toLowerCase().includes(q))
      .slice(0, 12)
  }, [products, productQ])

  async function onAdd(productId?: string, productName?: string) {
    const n = (productName ?? name).trim()
    if (!n) return
    setBusy(true)
    setError(null)
    try {
      await addItem({
        listId,
        name: n,
        productId,
        qtyPlanned: Number(qty) || 1,
        unitPrice: price === '' ? null : Number(price),
        addToCart: toCart,
      })
      setAddOpen(false)
      setName('')
      setPrice('')
      setQty('1')
      setProductQ('')
      setToCart(false)
    } catch (e) {
      setError(e instanceof Error ? e.message : 'Error')
    } finally {
      setBusy(false)
    }
  }

  async function onFinalize() {
    if (!confirm('¿Finalizar compra? La lista quedará completada.')) return
    setBusy(true)
    setError(null)
    try {
      await finalizePurchase(listId)
      nav(`/tiendas/${storeId}`)
    } catch (e) {
      setError(e instanceof Error ? e.message : 'Error')
    } finally {
      setBusy(false)
    }
  }

  if (list === null) {
    return (
      <div className="flex flex-1 items-center justify-center">
        <div className="h-8 w-8 animate-spin rounded-full border-2 border-forest border-t-transparent" />
      </div>
    )
  }

  if (!list) {
    return (
      <div className="flex flex-1 flex-col">
        <AppHeader title="Lista" backTo={`/tiendas/${storeId}`} />
        <p className="p-6 text-center text-sm text-forest-muted">Lista no encontrada</p>
      </div>
    )
  }

  return (
    <div className="relative flex min-h-0 flex-1 flex-col">
      <AppHeader title={String(list.name)} backTo={`/tiendas/${storeId}`} />

      <div className="flex gap-2 px-4 pb-2">
        <div className="flex-1 rounded-2xl bg-card px-3 py-2 ring-1 ring-forest/8">
          <p className="text-[10px] font-semibold uppercase text-forest-muted">Lista</p>
          <p className="font-bold text-forest">{formatUsd(totals.total)}</p>
        </div>
        <div className="flex-1 rounded-2xl bg-forest px-3 py-2 text-white">
          <p className="text-[10px] font-semibold uppercase text-white/70">Carrito</p>
          <p className="font-bold">{formatUsd(totals.cart)}</p>
          <p className="text-[11px] text-white/70">
            {toBs(totals.cart) != null ? formatBs(toBs(totals.cart)!) : '—'}
          </p>
        </div>
      </div>

      <div className="min-h-0 flex-1 overflow-y-auto px-4 pb-36">
        {error ? <p className="mb-2 text-sm text-danger">{error}</p> : null}

        <h3 className="mb-2 text-xs font-bold uppercase tracking-wide text-forest-muted">
          Por comprar ({pending.length})
        </h3>
        <ul className="mb-5 flex flex-col gap-2">
          {pending.map((i) => (
            <ItemRow
              key={i.id}
              name={String(i.name)}
              meta={`${i.qty_planned ?? 1} ${i.unit_abbr ?? 'un'} · ${formatUsd(itemCost(i))}`}
              onToggle={() => void setItemStatus(i.id, 'in_cart')}
              onPrice={(v) => void updateItem(i.id, { unitPrice: v })}
              price={Number(i.unit_price ?? 0)}
            />
          ))}
          {pending.length === 0 ? (
            <p className="text-sm text-forest-muted">Nada pendiente</p>
          ) : null}
        </ul>

        <h3 className="mb-2 text-xs font-bold uppercase tracking-wide text-forest-muted">
          En carrito ({cart.length})
        </h3>
        <ul className="flex flex-col gap-2">
          {cart.map((i) => (
            <ItemRow
              key={i.id}
              name={String(i.name)}
              meta={`${i.qty_bought ?? i.qty_planned ?? 1} ${i.unit_abbr ?? 'un'} · ${formatUsd(itemCost(i))}`}
              inCart
              onToggle={() => void setItemStatus(i.id, 'pending')}
              onPrice={(v) => void updateItem(i.id, { unitPrice: v })}
              price={Number(i.unit_price ?? 0)}
            />
          ))}
          {cart.length === 0 ? (
            <p className="text-sm text-forest-muted">Carrito vacío</p>
          ) : null}
        </ul>
      </div>

      <div
        className="absolute inset-x-0 bottom-16 z-20 flex gap-2 border-t border-forest/10 bg-mint/95 px-4 pt-3 backdrop-blur"
        style={{ paddingBottom: 'max(12px, env(safe-area-inset-bottom))' }}
      >
        <button
          type="button"
          onClick={() => void clearCart(listId)}
          className="rounded-full bg-card px-4 py-3 text-sm font-semibold text-forest ring-1 ring-forest/10"
        >
          Vaciar
        </button>
        <button
          type="button"
          disabled={busy || cart.length === 0}
          onClick={() => void onFinalize()}
          className="flex-1 rounded-full bg-forest py-3 text-sm font-semibold text-mint disabled:opacity-50"
        >
          Finalizar compra
        </button>
        <button
          type="button"
          onClick={() => setAddOpen(true)}
          className="flex h-12 w-12 items-center justify-center rounded-full bg-forest text-mint"
          aria-label="Agregar"
        >
          <Plus size={22} />
        </button>
      </div>

      <BottomSheet
        open={addOpen}
        onClose={() => setAddOpen(false)}
        title="Agregar producto"
        subtitle="Inventario o nuevo"
      >
        <div className="flex flex-col gap-3 pb-2">
          <input
            placeholder="Buscar o escribir nombre"
            value={productQ || name}
            onChange={(e) => {
              setProductQ(e.target.value)
              setName(e.target.value)
            }}
            className="w-full rounded-2xl bg-field px-4 py-3 text-forest outline-none ring-1 ring-forest/10"
          />
          {productHits.length > 0 ? (
            <ul className="max-h-36 overflow-y-auto rounded-2xl bg-field/60">
              {productHits.map((p) => (
                <li key={p.id}>
                  <button
                    type="button"
                    className="flex w-full justify-between px-3 py-2.5 text-left text-sm text-forest hover:bg-card"
                    onClick={() =>
                      void onAdd(
                        p.id,
                        String(p.name),
                      )
                    }
                  >
                    <span>{String(p.name)}</span>
                    {p.base_price != null ? (
                      <span className="text-forest-muted">
                        {formatUsd(Number(p.base_price))}
                      </span>
                    ) : null}
                  </button>
                </li>
              ))}
            </ul>
          ) : null}
          <div className="flex gap-2">
            <input
              type="number"
              min={0.001}
              step="any"
              placeholder="Cant."
              value={qty}
              onChange={(e) => setQty(e.target.value)}
              className="w-24 rounded-2xl bg-field px-3 py-3 text-forest outline-none ring-1 ring-forest/10"
            />
            <input
              type="number"
              min={0}
              step="any"
              placeholder="Precio $"
              value={price}
              onChange={(e) => setPrice(e.target.value)}
              className="flex-1 rounded-2xl bg-field px-3 py-3 text-forest outline-none ring-1 ring-forest/10"
            />
          </div>
          <label className="flex items-center gap-2 text-sm text-forest">
            <input
              type="checkbox"
              checked={toCart}
              onChange={(e) => setToCart(e.target.checked)}
            />
            Agregar directo al carrito
          </label>
          <button
            type="button"
            disabled={busy || !name.trim()}
            onClick={() => void onAdd()}
            className="rounded-full bg-forest py-3.5 font-semibold text-mint disabled:opacity-50"
          >
            Agregar
          </button>
        </div>
      </BottomSheet>
    </div>
  )
}

function ItemRow({
  name,
  meta,
  inCart,
  onToggle,
  onPrice,
  price,
}: {
  name: string
  meta: string
  inCart?: boolean
  onToggle: () => void
  onPrice: (v: number) => void
  price: number
}) {
  return (
    <li className="flex items-center gap-2 rounded-2xl bg-card px-3 py-2.5 ring-1 ring-forest/5">
      <button
        type="button"
        onClick={onToggle}
        className={[
          'flex h-9 w-9 shrink-0 items-center justify-center rounded-xl',
          inCart ? 'bg-forest text-mint' : 'bg-field text-forest',
        ].join(' ')}
        aria-label={inCart ? 'Quitar del carrito' : 'Al carrito'}
      >
        {inCart ? <Check size={18} /> : <ShoppingCart size={16} />}
      </button>
      <div className="min-w-0 flex-1">
        <p className="truncate font-semibold text-forest">{name}</p>
        <p className="text-xs text-forest-muted">{meta}</p>
      </div>
      <input
        type="number"
        step="any"
        min={0}
        defaultValue={price || ''}
        onBlur={(e) => {
          const v = e.target.value === '' ? 0 : Number(e.target.value)
          if (Number.isFinite(v)) onPrice(v)
        }}
        className="w-20 rounded-xl bg-field px-2 py-1.5 text-right text-sm text-forest outline-none"
        title="Precio USD"
      />
    </li>
  )
}
