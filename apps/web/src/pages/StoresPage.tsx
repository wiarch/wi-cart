import { MoreVertical, Plus, Search, Store as StoreIcon } from 'lucide-react'
import { useMemo, useState } from 'react'
import { useNavigate } from 'react-router-dom'
import { AppHeader } from '../components/AppHeader'
import { BottomSheet } from '../components/BottomSheet'
import { useLiveQuery } from '../hooks/useLiveQuery'
import { useRates } from '../hooks/useRates'
import { iconFor } from '../lib/categoryStyle'
import { formatBs, formatUsd, listTotals, pluralize } from '../lib/money'
import type { SyncRow } from '../db/schema'
import {
  createStore,
  deleteStore,
  getActiveLists,
  getAllItems,
  getStores,
  renameStore,
  shareStoreByEmail,
} from '../services/repo'

type MenuTarget = SyncRow | null

export function StoresPage() {
  const nav = useNavigate()
  const { rate, toBs, refresh } = useRates()
  const stores = useLiveQuery(() => getStores(), []) ?? []
  const lists = useLiveQuery(() => getActiveLists(), []) ?? []
  const items = useLiveQuery(() => getAllItems(), []) ?? []

  const [query, setQuery] = useState('')
  const [createOpen, setCreateOpen] = useState(false)
  const [editOpen, setEditOpen] = useState(false)
  const [shareOpen, setShareOpen] = useState(false)
  const [menu, setMenu] = useState<MenuTarget>(null)
  const [name, setName] = useState('')
  const [location, setLocation] = useState('')
  const [shareEmail, setShareEmail] = useState('')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const [rateBusy, setRateBusy] = useState(false)

  const cartAll = useMemo(() => {
    const activeIds = new Set(lists.map((l) => l.id))
    return listTotals(
      items.filter((i) => activeIds.has(String(i.shopping_list_id))),
    ).cart
  }, [items, lists])

  const filtered = useMemo(() => {
    const q = query.trim().toLowerCase()
    if (!q) return stores
    return stores.filter((s) =>
      [s.name, s.location, s.notes]
        .filter(Boolean)
        .some((v) => String(v).toLowerCase().includes(q)),
    )
  }, [stores, query])

  function listsFor(storeId: string) {
    return lists.filter((l) => l.store_id === storeId)
  }

  function cartFor(storeId: string) {
    const ids = new Set(listsFor(storeId).map((l) => l.id))
    return listTotals(items.filter((i) => ids.has(String(i.shopping_list_id)))).cart
  }

  async function onCreate() {
    if (!name.trim()) return
    setBusy(true)
    try {
      const s = await createStore({ name, location })
      setCreateOpen(false)
      setName('')
      setLocation('')
      nav(`/tiendas/${s.id}`)
    } finally {
      setBusy(false)
    }
  }

  async function onRename() {
    if (!menu || !name.trim()) return
    setBusy(true)
    try {
      await renameStore(menu.id, name)
      setEditOpen(false)
      setMenu(null)
    } finally {
      setBusy(false)
    }
  }

  async function onDelete() {
    if (!menu) return
    if (!confirm(`¿Eliminar «${String(menu.name)}» y sus listas?`)) return
    await deleteStore(menu.id)
    setMenu(null)
  }

  async function onShare() {
    if (!menu) return
    setBusy(true)
    setError(null)
    try {
      await shareStoreByEmail(menu.id, shareEmail)
      setShareOpen(false)
      setShareEmail('')
      setMenu(null)
    } catch (e) {
      setError(e instanceof Error ? e.message : 'Error al compartir')
    } finally {
      setBusy(false)
    }
  }

  const bs = toBs(cartAll)

  return (
    <div className="relative flex min-h-0 flex-1 flex-col">
      <AppHeader title="Tiendas" showRateSync />

      <div className="min-h-0 flex-1 overflow-y-auto px-4 pb-28">
        <div className="mt-1 flex items-center gap-2 rounded-2xl bg-card px-3 py-2.5 ring-1 ring-forest/8">
          <Search size={18} className="shrink-0 text-forest-muted" />
          <input
            value={query}
            onChange={(e) => setQuery(e.target.value)}
            placeholder="Buscar tienda"
            className="w-full bg-transparent text-sm text-forest outline-none placeholder:text-forest-muted"
          />
        </div>

        {/* Hero En carrito */}
        <div className="relative mt-3 rounded-2xl bg-forest px-[18px] pb-[18px] pt-4 shadow-[0_6px_16px_rgba(36,75,60,0.28)]">
          <button
            type="button"
            disabled={rateBusy}
            onClick={() => {
              setRateBusy(true)
              void refresh()
                .catch(() => undefined)
                .finally(() => setRateBusy(false))
            }}
            className="absolute right-3 top-3 rounded-full bg-white/14 px-2.5 py-1 text-[11px] font-semibold text-white/90"
          >
            Tasa BCV: {rate != null ? `${formatBs(rate).replace(' Bs', '')} Bs` : '—'} ↻
          </button>
          <p className="text-[13px] font-semibold tracking-wide text-white/80">En carrito</p>
          <p className="mt-1.5 text-[28px] font-extrabold leading-none tracking-tight text-white">
            {formatUsd(cartAll)}
          </p>
          <p className="mt-1 text-sm font-medium text-white/70">
            {bs != null ? formatBs(bs) : '— Bs'}
          </p>
        </div>

        <div className="mt-5 mb-2 flex items-baseline justify-between">
          <h2 className="text-base font-semibold text-forest">Mis tiendas</h2>
          <span className="text-sm text-forest-muted">
            {pluralize(filtered.length, 'tienda', 'tiendas')}
          </span>
        </div>

        {filtered.length === 0 ? (
          <p className="mt-8 text-center text-sm text-forest-muted">
            Sin tiendas. Toca + para crear una.
          </p>
        ) : (
          <ul className="flex flex-col gap-3">
            {filtered.map((s) => {
              const nLists = listsFor(s.id).length
              const cart = cartFor(s.id)
              const cartBs = toBs(cart)
              const Icon = s.icon ? iconFor(String(s.icon)) : StoreIcon
              return (
                <li
                  key={s.id}
                  className="flex items-center gap-1 rounded-2xl bg-card py-3 pl-3 pr-1 shadow-[0_2px_8px_rgba(0,0,0,0.06)]"
                >
                  <button
                    type="button"
                    className="flex min-w-0 flex-1 items-center gap-3 text-left"
                    onClick={() => nav(`/tiendas/${s.id}`)}
                  >
                    <div className="flex h-11 w-11 shrink-0 items-center justify-center rounded-xl bg-field text-forest">
                      <Icon size={22} />
                    </div>
                    <div className="min-w-0 flex-1">
                      <p className="truncate text-base font-bold text-forest">
                        {String(s.name)}
                      </p>
                      <p className="mt-0.5 text-xs text-forest-muted">
                        {pluralize(nLists, 'lista', 'listas')} • Carrito
                      </p>
                    </div>
                    <div className="shrink-0 text-right">
                      <p className="text-base font-bold text-forest">
                        {formatUsd(cart)}
                      </p>
                      <p className="text-xs text-forest-muted">
                        {cartBs != null ? formatBs(cartBs) : '— Bs'}
                      </p>
                    </div>
                  </button>
                  <button
                    type="button"
                    className="flex h-10 w-8 shrink-0 items-center justify-center rounded-full text-forest"
                    onClick={() => setMenu(s)}
                    aria-label="Menú tienda"
                  >
                    <MoreVertical size={20} />
                  </button>
                </li>
              )
            })}
          </ul>
        )}
      </div>

      <button
        type="button"
        onClick={() => {
          setName('')
          setLocation('')
          setCreateOpen(true)
        }}
        className="absolute bottom-4 right-5 z-20 flex h-14 w-14 items-center justify-center rounded-full bg-forest text-mint shadow-lg"
        aria-label="Nueva tienda"
      >
        <Plus size={26} />
      </button>

      {/* Store overflow */}
      <BottomSheet
        open={!!menu && !editOpen && !shareOpen}
        onClose={() => setMenu(null)}
        title={menu ? String(menu.name) : 'Tienda'}
        subtitle="Opciones"
      >
        <div className="flex flex-col gap-1 pb-2">
          <button
            type="button"
            className="rounded-xl px-3 py-3 text-left font-medium text-forest hover:bg-field"
            onClick={() => {
              setName(String(menu?.name ?? ''))
              setEditOpen(true)
            }}
          >
            Editar nombre
          </button>
          <button
            type="button"
            className="rounded-xl px-3 py-3 text-left font-medium text-forest hover:bg-field"
            onClick={() => {
              setShareEmail('')
              setError(null)
              setShareOpen(true)
            }}
          >
            Compartir
          </button>
          <button
            type="button"
            className="rounded-xl px-3 py-3 text-left font-medium text-danger hover:bg-field"
            onClick={() => void onDelete()}
          >
            Eliminar
          </button>
        </div>
      </BottomSheet>

      <BottomSheet
        open={createOpen}
        onClose={() => setCreateOpen(false)}
        title="Nueva tienda"
      >
        <div className="flex flex-col gap-3 pb-2">
          <input
            placeholder="Nombre"
            value={name}
            onChange={(e) => setName(e.target.value)}
            className="w-full rounded-2xl bg-field px-4 py-3 text-forest outline-none ring-1 ring-forest/10"
          />
          <input
            placeholder="Ubicación (opcional)"
            value={location}
            onChange={(e) => setLocation(e.target.value)}
            className="w-full rounded-2xl bg-field px-4 py-3 text-forest outline-none ring-1 ring-forest/10"
          />
          <button
            type="button"
            disabled={busy || !name.trim()}
            onClick={() => void onCreate()}
            className="rounded-full bg-forest py-3.5 font-semibold text-mint disabled:opacity-50"
          >
            Guardar
          </button>
        </div>
      </BottomSheet>

      <BottomSheet
        open={editOpen}
        onClose={() => setEditOpen(false)}
        title="Editar tienda"
      >
        <div className="flex flex-col gap-3 pb-2">
          <input
            value={name}
            onChange={(e) => setName(e.target.value)}
            className="w-full rounded-2xl bg-field px-4 py-3 text-forest outline-none ring-1 ring-forest/10"
          />
          <button
            type="button"
            disabled={busy || !name.trim()}
            onClick={() => void onRename()}
            className="rounded-full bg-forest py-3.5 font-semibold text-mint disabled:opacity-50"
          >
            Guardar
          </button>
        </div>
      </BottomSheet>

      <BottomSheet
        open={shareOpen}
        onClose={() => setShareOpen(false)}
        title="Compartir tienda"
        subtitle="Copia la tienda a otra cuenta (email)"
      >
        <div className="flex flex-col gap-3 pb-2">
          <input
            type="email"
            placeholder="@usuario o email"
            value={shareEmail}
            onChange={(e) => setShareEmail(e.target.value)}
            className="w-full rounded-2xl bg-field px-4 py-3 text-forest outline-none ring-1 ring-forest/10"
          />
          {error ? <p className="text-sm text-danger">{error}</p> : null}
          <button
            type="button"
            disabled={busy || !shareEmail.trim()}
            onClick={() => void onShare()}
            className="rounded-full bg-forest py-3.5 font-semibold text-mint disabled:opacity-50"
          >
            Enviar
          </button>
        </div>
      </BottomSheet>
    </div>
  )
}
