import { MoreVertical, Package, Plus, Search } from 'lucide-react'
import { useMemo, useState } from 'react'
import { AppHeader } from '../components/AppHeader'
import { BottomSheet } from '../components/BottomSheet'
import { useLiveQuery } from '../hooks/useLiveQuery'
import {
  FEATURED_ICON_KEYS,
  PRESET_COLORS,
  iconFor,
  parseColor,
  withAlpha,
} from '../lib/categoryStyle'
import { formatUsd, pluralize } from '../lib/money'
import type { SyncRow } from '../db/schema'
import {
  deleteCategory,
  deleteProduct,
  getCategories,
  getProducts,
  upsertCategory,
  upsertProduct,
} from '../services/repo'

type Tab = 'products' | 'categories'

export function InventoryPage() {
  const [tab, setTab] = useState<Tab>('products')
  const products = useLiveQuery(() => getProducts(), []) ?? []
  const categories = useLiveQuery(() => getCategories(), []) ?? []

  const [pq, setPq] = useState('')
  const [cq, setCq] = useState('')
  const [editor, setEditor] = useState<'product' | 'category' | null>(null)
  const [editId, setEditId] = useState<string | null>(null)
  const [menu, setMenu] = useState<{ type: Tab; row: SyncRow } | null>(null)

  const [pName, setPName] = useState('')
  const [pPrice, setPPrice] = useState('')
  const [pUnit, setPUnit] = useState('un')
  const [pCat, setPCat] = useState('')
  const [cName, setCName] = useState('')
  const [cIcon, setCIcon] = useState('category')
  const [cColor, setCColor] = useState(PRESET_COLORS[0])
  const [busy, setBusy] = useState(false)

  const catMap = useMemo(() => {
    const m = new Map<string, SyncRow>()
    for (const c of categories) m.set(c.id, c)
    return m
  }, [categories])

  const filteredProducts = useMemo(() => {
    const q = pq.trim().toLowerCase()
    return products.filter((p) => {
      if (!q) return true
      const cat = p.category_id ? catMap.get(String(p.category_id)) : undefined
      return [p.name, p.brand, p.barcode, p.description, cat?.name]
        .filter(Boolean)
        .some((v) => String(v).toLowerCase().includes(q))
    })
  }, [products, pq, catMap])

  const grouped = useMemo(() => {
    const groups = new Map<string | null, SyncRow[]>()
    for (const p of filteredProducts) {
      const cid =
        p.category_id && catMap.has(String(p.category_id))
          ? String(p.category_id)
          : null
      const list = groups.get(cid) ?? []
      list.push(p)
      groups.set(cid, list)
    }
    const keys = [...groups.keys()].sort((a, b) => {
      if (a == null) return 1
      if (b == null) return -1
      return String(catMap.get(a)?.name ?? '').localeCompare(
        String(catMap.get(b)?.name ?? ''),
        'es',
      )
    })
    return keys.map((k) => ({
      key: k,
      label: k == null ? 'Sin categoría' : String(catMap.get(k)?.name ?? '—'),
      color: k == null ? '#244B3C' : parseColor(String(catMap.get(k)?.color ?? '')),
      icon: k == null ? 'category' : String(catMap.get(k)?.icon ?? 'category'),
      items: groups.get(k) ?? [],
    }))
  }, [filteredProducts, catMap])

  const filteredCats = useMemo(() => {
    const q = cq.trim().toLowerCase()
    return categories.filter(
      (c) => !q || String(c.name).toLowerCase().includes(q),
    )
  }, [categories, cq])

  function productCount(catId: string) {
    return products.filter((p) => p.category_id === catId).length
  }

  function openNewProduct() {
    setEditId(null)
    setPName('')
    setPPrice('')
    setPUnit('un')
    setPCat('')
    setEditor('product')
  }

  function openEditProduct(p: SyncRow) {
    setEditId(p.id)
    setPName(String(p.name ?? ''))
    setPPrice(p.base_price != null ? String(p.base_price) : '')
    setPUnit(String(p.unit_abbr ?? 'un'))
    setPCat(p.category_id ? String(p.category_id) : '')
    setMenu(null)
    setEditor('product')
  }

  function openNewCategory() {
    setEditId(null)
    setCName('')
    setCIcon('category')
    setCColor(PRESET_COLORS[0])
    setEditor('category')
  }

  function openEditCategory(c: SyncRow) {
    setEditId(c.id)
    setCName(String(c.name ?? ''))
    setCIcon(String(c.icon ?? 'category'))
    setCColor(parseColor(String(c.color ?? PRESET_COLORS[0])))
    setMenu(null)
    setEditor('category')
  }

  async function saveProduct() {
    if (!pName.trim()) return
    setBusy(true)
    try {
      await upsertProduct({
        id: editId ?? undefined,
        name: pName,
        categoryId: pCat || null,
        unitAbbr: pUnit || 'un',
        basePrice: pPrice === '' ? null : Number(pPrice),
      })
      setEditor(null)
    } finally {
      setBusy(false)
    }
  }

  async function saveCategory() {
    if (!cName.trim()) return
    setBusy(true)
    try {
      await upsertCategory({
        id: editId ?? undefined,
        name: cName,
        icon: cIcon,
        color: cColor,
      })
      setEditor(null)
    } finally {
      setBusy(false)
    }
  }

  return (
    <div className="relative flex min-h-0 flex-1 flex-col">
      <AppHeader title="Inventario" />

      <div className="px-4 pb-2">
        <div className="flex rounded-full bg-[#C5D9C8] p-1">
          <button
            type="button"
            onClick={() => setTab('products')}
            className={[
              'flex-1 rounded-full py-2 text-sm font-semibold transition',
              tab === 'products'
                ? 'bg-card text-forest shadow-sm'
                : 'text-forest-muted',
            ].join(' ')}
          >
            Productos ({products.length})
          </button>
          <button
            type="button"
            onClick={() => setTab('categories')}
            className={[
              'flex-1 rounded-full py-2 text-sm font-semibold transition',
              tab === 'categories'
                ? 'bg-card text-forest shadow-sm'
                : 'text-forest-muted',
            ].join(' ')}
          >
            Categorías ({categories.length})
          </button>
        </div>
      </div>

      <div className="min-h-0 flex-1 overflow-y-auto px-4 pb-28">
        {tab === 'products' ? (
          <>
            <div className="mb-3 flex items-center gap-2 rounded-2xl bg-card px-3 py-2.5 ring-1 ring-forest/8">
              <Search size={18} className="text-forest-muted" />
              <input
                value={pq}
                onChange={(e) => setPq(e.target.value)}
                placeholder="Buscar producto"
                className="w-full bg-transparent text-sm text-forest outline-none placeholder:text-forest-muted"
              />
            </div>
            {grouped.length === 0 ? (
              <p className="mt-10 text-center text-sm text-forest-muted">
                Sin productos
              </p>
            ) : (
              grouped.map((g) => {
                const Icon = iconFor(g.icon)
                return (
                  <section key={g.key ?? 'none'} className="mb-4">
                    <div className="mb-2 flex items-center gap-2">
                      <div
                        className="flex h-7 w-7 items-center justify-center rounded-lg"
                        style={{ background: withAlpha(g.color, 0.15), color: g.color }}
                      >
                        <Icon size={14} />
                      </div>
                      <h3 className="text-sm font-semibold text-forest">{g.label}</h3>
                      <span className="text-xs text-forest-muted">{g.items.length}</span>
                    </div>
                    <ul className="flex flex-col gap-2">
                      {g.items.map((p) => (
                        <li
                          key={p.id}
                          className="relative flex items-center gap-3 rounded-2xl bg-card px-3 py-3 shadow-sm ring-1 ring-forest/5"
                        >
                          <div
                            className="flex h-10 w-10 shrink-0 items-center justify-center rounded-xl"
                            style={{
                              background: withAlpha(g.color, 0.12),
                              color: g.color,
                            }}
                          >
                            <Package size={18} />
                          </div>
                          <div className="min-w-0 flex-1 pr-8">
                            <p className="truncate font-bold text-forest">
                              {String(p.name)}
                            </p>
                            <p className="text-xs text-forest-muted">
                              {String(p.unit_abbr ?? 'un')}
                              {g.key ? ` · ${g.label}` : ''}
                            </p>
                          </div>
                          {p.base_price != null && Number(p.base_price) > 0 ? (
                            <span className="mr-6 text-sm font-semibold text-forest">
                              {formatUsd(Number(p.base_price))}
                            </span>
                          ) : (
                            <span className="mr-6 rounded-full bg-field px-2 py-0.5 text-[11px] font-semibold text-forest-muted">
                              Sin precio
                            </span>
                          )}
                          <button
                            type="button"
                            className="absolute right-1.5 top-1/2 -translate-y-1/2 p-2 text-forest-muted"
                            onClick={() => setMenu({ type: 'products', row: p })}
                          >
                            <MoreVertical size={18} />
                          </button>
                        </li>
                      ))}
                    </ul>
                  </section>
                )
              })
            )}
          </>
        ) : (
          <>
            <div className="mb-3 flex items-center gap-2 rounded-2xl bg-card px-3 py-2.5 ring-1 ring-forest/8">
              <Search size={18} className="text-forest-muted" />
              <input
                value={cq}
                onChange={(e) => setCq(e.target.value)}
                placeholder="Buscar categoría"
                className="w-full bg-transparent text-sm text-forest outline-none placeholder:text-forest-muted"
              />
            </div>
            {filteredCats.length === 0 ? (
              <p className="mt-10 text-center text-sm text-forest-muted">
                Sin categorías
              </p>
            ) : (
              <ul className="flex flex-col gap-2">
                {filteredCats.map((c) => {
                  const color = parseColor(String(c.color ?? ''))
                  const Icon = iconFor(String(c.icon ?? 'category'))
                  const n = productCount(c.id)
                  return (
                    <li
                      key={c.id}
                      className="relative flex items-center gap-3 rounded-2xl bg-card px-3 py-3 shadow-sm ring-1 ring-forest/5"
                    >
                      <div
                        className="flex h-10 w-10 shrink-0 items-center justify-center rounded-xl"
                        style={{ background: withAlpha(color, 0.18), color }}
                      >
                        <Icon size={18} />
                      </div>
                      <div className="min-w-0 flex-1 pr-8">
                        <p className="truncate font-bold text-forest">
                          {String(c.name)}
                        </p>
                        <p className="text-xs text-forest-muted">
                          {pluralize(n, 'producto', 'productos')}
                        </p>
                      </div>
                      <button
                        type="button"
                        className="absolute right-1.5 top-1/2 -translate-y-1/2 p-2 text-forest-muted"
                        onClick={() => setMenu({ type: 'categories', row: c })}
                      >
                        <MoreVertical size={18} />
                      </button>
                    </li>
                  )
                })}
              </ul>
            )}
          </>
        )}
      </div>

      <button
        type="button"
        onClick={() => (tab === 'products' ? openNewProduct() : openNewCategory())}
        className="absolute bottom-24 right-4 z-20 flex items-center gap-2 rounded-full bg-forest px-5 py-3.5 font-semibold text-mint shadow-lg"
      >
        <Plus size={20} />
        {tab === 'products' ? 'Producto' : 'Categoría'}
      </button>

      <BottomSheet
        open={!!menu}
        onClose={() => setMenu(null)}
        title={menu ? String(menu.row.name) : ''}
      >
        <div className="flex flex-col gap-1 pb-2">
          <button
            type="button"
            className="rounded-xl px-3 py-3 text-left font-medium text-forest hover:bg-field"
            onClick={() => {
              if (!menu) return
              if (menu.type === 'products') openEditProduct(menu.row)
              else openEditCategory(menu.row)
            }}
          >
            Editar
          </button>
          <button
            type="button"
            className="rounded-xl px-3 py-3 text-left font-medium text-danger hover:bg-field"
            onClick={() => {
              if (!menu) return
              const label = String(menu.row.name)
              if (!confirm(`¿Eliminar «${label}»?`)) return
              void (menu.type === 'products'
                ? deleteProduct(menu.row.id)
                : deleteCategory(menu.row.id))
              setMenu(null)
            }}
          >
            Eliminar
          </button>
        </div>
      </BottomSheet>

      <BottomSheet
        open={editor === 'product'}
        onClose={() => setEditor(null)}
        title={editId ? 'Editar producto' : 'Nuevo producto'}
      >
        <div className="flex flex-col gap-3 pb-2">
          <input
            placeholder="Nombre"
            value={pName}
            onChange={(e) => setPName(e.target.value)}
            className="w-full rounded-2xl bg-field px-4 py-3 text-forest outline-none ring-1 ring-forest/10"
          />
          <div className="flex gap-2">
            <input
              placeholder="Unidad"
              value={pUnit}
              onChange={(e) => setPUnit(e.target.value)}
              className="w-24 rounded-2xl bg-field px-3 py-3 text-forest outline-none ring-1 ring-forest/10"
            />
            <input
              type="number"
              step="any"
              placeholder="Precio $"
              value={pPrice}
              onChange={(e) => setPPrice(e.target.value)}
              className="flex-1 rounded-2xl bg-field px-3 py-3 text-forest outline-none ring-1 ring-forest/10"
            />
          </div>
          <select
            value={pCat}
            onChange={(e) => setPCat(e.target.value)}
            className="w-full rounded-2xl bg-field px-4 py-3 text-forest outline-none ring-1 ring-forest/10"
          >
            <option value="">Sin categoría</option>
            {categories.map((c) => (
              <option key={c.id} value={c.id}>
                {String(c.name)}
              </option>
            ))}
          </select>
          <button
            type="button"
            disabled={busy || !pName.trim()}
            onClick={() => void saveProduct()}
            className="rounded-full bg-forest py-3.5 font-semibold text-mint disabled:opacity-50"
          >
            Guardar
          </button>
        </div>
      </BottomSheet>

      <BottomSheet
        open={editor === 'category'}
        onClose={() => setEditor(null)}
        title={editId ? 'Editar categoría' : 'Nueva categoría'}
      >
        <div className="flex flex-col gap-3 pb-2">
          <input
            placeholder="Nombre"
            value={cName}
            onChange={(e) => setCName(e.target.value)}
            className="w-full rounded-2xl bg-field px-4 py-3 text-forest outline-none ring-1 ring-forest/10"
          />
          <p className="text-xs font-semibold text-forest-muted">Ícono</p>
          <div className="grid grid-cols-8 gap-2">
            {FEATURED_ICON_KEYS.map((k) => {
              const Icon = iconFor(k)
              const active = cIcon === k
              return (
                <button
                  key={k}
                  type="button"
                  onClick={() => setCIcon(k)}
                  className={[
                    'flex h-9 w-9 items-center justify-center rounded-xl',
                    active ? 'bg-forest text-mint' : 'bg-field text-forest',
                  ].join(' ')}
                >
                  <Icon size={16} />
                </button>
              )
            })}
          </div>
          <p className="text-xs font-semibold text-forest-muted">Color</p>
          <div className="flex flex-wrap gap-2">
            {PRESET_COLORS.map((hex) => (
              <button
                key={hex}
                type="button"
                onClick={() => setCColor(hex)}
                className="h-8 w-8 rounded-full"
                style={{
                  background: hex,
                  outline:
                    cColor === hex ? `2px solid ${hex}` : '2px solid transparent',
                  outlineOffset: 2,
                }}
              />
            ))}
          </div>
          <button
            type="button"
            disabled={busy || !cName.trim()}
            onClick={() => void saveCategory()}
            className="rounded-full bg-forest py-3.5 font-semibold text-mint disabled:opacity-50"
          >
            Guardar
          </button>
        </div>
      </BottomSheet>
    </div>
  )
}
