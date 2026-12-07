import { MoreVertical, Plus, ShoppingBag } from 'lucide-react'
import { useMemo, useState } from 'react'
import { useNavigate, useParams } from 'react-router-dom'
import { AppHeader } from '../components/AppHeader'
import { BottomSheet } from '../components/BottomSheet'
import { useLiveQuery } from '../hooks/useLiveQuery'
import { useRates } from '../hooks/useRates'
import { formatBs, formatUsd, listTotals, pluralize } from '../lib/money'
import {
  createList,
  deleteList,
  getAllItems,
  getListsForStore,
  getStore,
  getStoreBudget,
  renameList,
  showStoreBudgetEnabled,
} from '../services/repo'

export function StoreListsPage() {
  const { storeId = '' } = useParams()
  const nav = useNavigate()
  const { toBs } = useRates()
  const store = useLiveQuery(() => getStore(storeId), [storeId])
  const lists = useLiveQuery(() => getListsForStore(storeId), [storeId]) ?? []
  const items = useLiveQuery(() => getAllItems(), []) ?? []

  const [createOpen, setCreateOpen] = useState(false)
  const [editOpen, setEditOpen] = useState(false)
  const [menuId, setMenuId] = useState<string | null>(null)
  const [name, setName] = useState('')
  const [busy, setBusy] = useState(false)

  const cart = useMemo(() => {
    const ids = new Set(lists.map((l) => l.id))
    return listTotals(items.filter((i) => ids.has(String(i.shopping_list_id)))).cart
  }, [lists, items])

  const budgetEnabled = showStoreBudgetEnabled()
  const budget = budgetEnabled ? getStoreBudget(storeId) : null
  const menuList = lists.find((l) => l.id === menuId)

  async function onCreate() {
    if (!name.trim()) return
    setBusy(true)
    try {
      const list = await createList(name, storeId)
      setCreateOpen(false)
      setName('')
      nav(`/tiendas/${storeId}/listas/${list.id}`)
    } finally {
      setBusy(false)
    }
  }

  async function onRename() {
    if (!menuId || !name.trim()) return
    setBusy(true)
    try {
      await renameList(menuId, name)
      setEditOpen(false)
      setMenuId(null)
    } finally {
      setBusy(false)
    }
  }

  if (store === null) {
    return (
      <div className="flex flex-1 items-center justify-center bg-mint">
        <div className="h-8 w-8 animate-spin rounded-full border-2 border-forest border-t-transparent" />
      </div>
    )
  }

  if (!store) {
    return (
      <div className="flex flex-1 flex-col">
        <AppHeader title="Tienda" backTo="/" />
        <p className="p-6 text-center text-sm text-forest-muted">Tienda no encontrada</p>
      </div>
    )
  }

  return (
    <div className="relative flex min-h-0 flex-1 flex-col">
      <AppHeader title={String(store.name)} backTo="/" showRateSync />

      <div className="min-h-0 flex-1 overflow-y-auto px-4 pb-28">
        <div
          className={`mt-2 grid gap-2 ${budgetEnabled ? 'grid-cols-2' : 'grid-cols-1'}`}
        >
          <div className="rounded-2xl bg-forest p-4 text-white">
            <p className="text-xs font-semibold text-white/75">Carrito</p>
            <p className="mt-1 text-xl font-extrabold">{formatUsd(cart)}</p>
            <p className="text-xs text-white/70">
              {toBs(cart) != null ? formatBs(toBs(cart)!) : '— Bs'}
            </p>
          </div>
          {budgetEnabled ? (
            <div className="rounded-2xl bg-card p-4 ring-1 ring-forest/8">
              <p className="text-xs font-semibold text-forest-muted">Presupuesto</p>
              {budget != null ? (
                <>
                  <p className="mt-1 text-xl font-extrabold text-forest">
                    {formatUsd(budget)}
                  </p>
                  <p className="text-xs text-forest-muted">
                    Disp. {formatUsd(Math.max(0, budget - cart))}
                  </p>
                </>
              ) : (
                <p className="mt-3 text-sm text-forest-muted">Sin definir</p>
              )}
            </div>
          ) : null}
        </div>

        <div className="mt-5 mb-2 flex items-baseline justify-between">
          <h2 className="font-semibold text-forest">Listas</h2>
          <span className="text-sm text-forest-muted">
            {pluralize(lists.length, 'lista', 'listas')}
          </span>
        </div>

        {lists.length === 0 ? (
          <p className="mt-8 text-center text-sm text-forest-muted">
            Sin listas. Crea una con +.
          </p>
        ) : (
          <ul className="flex flex-col gap-2">
            {lists.map((l) => {
              const own = items.filter((i) => i.shopping_list_id === l.id)
              const { total, cart: c } = listTotals(own)
              return (
                <li key={l.id} className="relative rounded-2xl bg-card ring-1 ring-forest/5">
                  <button
                    type="button"
                    className="flex w-full items-center gap-3 px-4 py-3 text-left"
                    onClick={() => nav(`/tiendas/${storeId}/listas/${l.id}`)}
                  >
                    <div className="flex h-10 w-10 items-center justify-center rounded-xl bg-field text-forest">
                      <ShoppingBag size={18} />
                    </div>
                    <div className="min-w-0 flex-1 pr-6">
                      <p className="truncate font-semibold text-forest">{String(l.name)}</p>
                      <p className="text-xs text-forest-muted">
                        Lista {formatUsd(total)} · Carrito {formatUsd(c)}
                      </p>
                    </div>
                  </button>
                  <button
                    type="button"
                    className="absolute right-2 top-1/2 -translate-y-1/2 p-2 text-forest-muted"
                    onClick={() => setMenuId(l.id)}
                  >
                    <MoreVertical size={18} />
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
          setCreateOpen(true)
        }}
        className="absolute bottom-4 right-5 z-20 flex h-14 w-14 items-center justify-center rounded-full bg-forest text-mint shadow-lg"
        aria-label="Nueva lista"
      >
        <Plus size={26} />
      </button>

      <BottomSheet
        open={!!menuId && !editOpen}
        onClose={() => setMenuId(null)}
        title={menuList ? String(menuList.name) : 'Lista'}
      >
        <div className="flex flex-col gap-1 pb-2">
          <button
            type="button"
            className="rounded-xl px-3 py-3 text-left font-medium text-forest hover:bg-field"
            onClick={() => {
              setName(String(menuList?.name ?? ''))
              setEditOpen(true)
            }}
          >
            Renombrar
          </button>
          <button
            type="button"
            className="rounded-xl px-3 py-3 text-left font-medium text-danger hover:bg-field"
            onClick={() => {
              if (menuId && confirm('¿Eliminar lista?')) {
                void deleteList(menuId)
                setMenuId(null)
              }
            }}
          >
            Eliminar
          </button>
        </div>
      </BottomSheet>

      <BottomSheet open={createOpen} onClose={() => setCreateOpen(false)} title="Nueva lista">
        <div className="flex flex-col gap-3 pb-2">
          <input
            value={name}
            onChange={(e) => setName(e.target.value)}
            placeholder="Nombre de la lista"
            className="w-full rounded-2xl bg-field px-4 py-3 text-forest outline-none ring-1 ring-forest/10"
          />
          <button
            type="button"
            disabled={busy || !name.trim()}
            onClick={() => void onCreate()}
            className="rounded-full bg-forest py-3.5 font-semibold text-mint disabled:opacity-50"
          >
            Crear
          </button>
        </div>
      </BottomSheet>

      <BottomSheet open={editOpen} onClose={() => setEditOpen(false)} title="Renombrar lista">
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
    </div>
  )
}
