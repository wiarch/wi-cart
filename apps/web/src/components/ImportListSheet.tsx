import { useState } from 'react'
import { useNavigate } from 'react-router-dom'
import { useLiveQuery } from '../hooks/useLiveQuery'
import { guessColor, guessIcon } from '../lib/categoryStyle'
import { parseListImport, type ImportedLine } from '../lib/listImportParser'
import {
  addItem,
  createList,
  createStore,
  getCategories,
  getStores,
  upsertCategory,
  upsertProduct,
} from '../services/repo'
import { BottomSheet } from './BottomSheet'

const NEW_STORE = '_new'

type Props = {
  open: boolean
  onClose: () => void
}

export function ImportListSheet({ open, onClose }: Props) {
  const nav = useNavigate()
  const stores = useLiveQuery(() => getStores(), [open]) ?? []
  const [text, setText] = useState('')
  const [lines, setLines] = useState<ImportedLine[] | null>(null)
  const [listTitle, setListTitle] = useState<string | null>(null)
  const [storeChoice, setStoreChoice] = useState<string>('')
  const [storeName, setStoreName] = useState('')
  const [storeLocation, setStoreLocation] = useState('')
  const [error, setError] = useState<string | null>(null)
  const [busy, setBusy] = useState(false)
  const [done, setDone] = useState(0)
  const [total, setTotal] = useState(0)

  function analyze() {
    const parsed = parseListImport(text)
    if (!parsed.lines.length) {
      setError('No se encontraron productos.')
      setLines(null)
      setListTitle(null)
      return
    }
    setError(null)
    setLines(parsed.lines)
    setListTitle(parsed.title)
    if (!storeChoice && stores.length) setStoreChoice(stores[0]!.id)
    if (!storeChoice && !stores.length) setStoreChoice(NEW_STORE)
  }

  async function runImport() {
    if (!lines?.length) return
    const choice =
      storeChoice || (stores.length ? stores[0]!.id : NEW_STORE)
    setBusy(true)
    setError(null)
    setDone(0)
    setTotal(lines.length)
    try {
      let storeId: string
      if (choice === NEW_STORE) {
        const name = storeName.trim()
        if (!name) throw new Error('Escribe el nombre de la tienda.')
        storeId = (await createStore({ name, location: storeLocation })).id
      } else {
        storeId = choice
      }

      const now = new Date()
      const stamp = `${now.getDate()}/${now.getMonth() + 1}/${now.getFullYear()}`
      const title = listTitle?.trim()
      const listName =
        title && title.length
          ? `${title} · ${stamp}`
          : `Importada ${stamp}`
      const list = await createList(listName, storeId)

      const cats = await getCategories()
      const categoryIds = new Map(cats.map((c) => [String(c.name), c.id]))

      for (let i = 0; i < lines.length; i++) {
        const line = lines[i]!
        let categoryId: string | null = null
        if (line.category) {
          let id = categoryIds.get(line.category)
          if (!id) {
            const row = await upsertCategory({
              name: line.category,
              icon: guessIcon(line.category),
              color: guessColor(line.category),
            })
            id = row.id
            categoryIds.set(line.category, id)
          }
          categoryId = id
        }
        const product = await upsertProduct({
          name: line.name,
          categoryId,
          unitAbbr: line.unitAbbr ?? 'un',
          basePrice: line.price ?? null,
        })
        await addItem({
          listId: list.id,
          name: line.name,
          productId: product.id,
          unitAbbr: line.unitAbbr ?? 'un',
          qtyPlanned: line.qty,
          unitPrice: line.price ?? null,
          notes: line.note ?? null,
        })
        setDone(i + 1)
      }

      onClose()
      setText('')
      setLines(null)
      nav(`/tiendas/${storeId}/listas/${list.id}`)
    } catch (e) {
      setError(e instanceof Error ? e.message : String(e))
    } finally {
      setBusy(false)
    }
  }

  return (
    <BottomSheet
      open={open}
      onClose={onClose}
      title="Importar lista"
      subtitle="Pega texto SoftList u otra lista"
    >
      {lines == null ? (
        <div className="flex flex-col gap-3 pb-4">
          <textarea
            value={text}
            onChange={(e) => setText(e.target.value)}
            rows={10}
            placeholder="Pega aquí la lista…"
            className="w-full resize-none rounded-2xl bg-field px-3 py-3 text-sm text-forest outline-none ring-1 ring-forest/10"
          />
          {error ? <p className="text-sm text-danger">{error}</p> : null}
          <button
            type="button"
            disabled={!text.trim()}
            onClick={analyze}
            className="rounded-full bg-forest py-3 font-semibold text-mint disabled:opacity-50"
          >
            Analizar
          </button>
        </div>
      ) : (
        <div className="flex flex-col gap-3 pb-4">
          <p className="text-sm text-forest-muted">
            {listTitle ? (
              <>
                Lista: <span className="font-semibold text-forest">{listTitle}</span>
                {' · '}
              </>
            ) : null}
            {lines.length} producto{lines.length === 1 ? '' : 's'}
          </p>
          <ul className="max-h-40 overflow-y-auto rounded-2xl bg-field px-3 py-2 text-sm text-forest">
            {lines.slice(0, 40).map((l, i) => (
              <li key={`${l.name}-${i}`} className="truncate py-0.5">
                {l.name}
                {l.qty !== 1 ? ` × ${l.qty}` : ''}
                {l.unitAbbr ? ` ${l.unitAbbr}` : ''}
              </li>
            ))}
            {lines.length > 40 ? (
              <li className="text-forest-muted">…y {lines.length - 40} más</li>
            ) : null}
          </ul>

          <label className="text-xs font-semibold text-forest-muted">
            Tienda
          </label>
          <select
            value={storeChoice || (stores[0]?.id ?? NEW_STORE)}
            onChange={(e) => setStoreChoice(e.target.value)}
            className="rounded-2xl bg-field px-3 py-2.5 text-sm text-forest outline-none"
          >
            {stores.map((s) => (
              <option key={s.id} value={s.id}>
                {String(s.name)}
              </option>
            ))}
            <option value={NEW_STORE}>+ Nueva tienda</option>
          </select>

          {(storeChoice === NEW_STORE || (!storeChoice && !stores.length)) && (
            <div className="flex flex-col gap-2">
              <input
                value={storeName}
                onChange={(e) => setStoreName(e.target.value)}
                placeholder="Nombre de tienda"
                className="rounded-2xl bg-field px-3 py-2.5 text-sm text-forest outline-none"
              />
              <input
                value={storeLocation}
                onChange={(e) => setStoreLocation(e.target.value)}
                placeholder="Ubicación (opcional)"
                className="rounded-2xl bg-field px-3 py-2.5 text-sm text-forest outline-none"
              />
            </div>
          )}

          {error ? <p className="text-sm text-danger">{error}</p> : null}
          {busy ? (
            <p className="text-center text-sm text-forest-muted">
              Importando {done}/{total}…
            </p>
          ) : null}

          <div className="flex gap-2">
            <button
              type="button"
              disabled={busy}
              onClick={() => {
                setLines(null)
                setError(null)
              }}
              className="flex-1 rounded-full bg-field py-3 font-semibold text-forest"
            >
              Atrás
            </button>
            <button
              type="button"
              disabled={busy}
              onClick={() => void runImport()}
              className="flex-1 rounded-full bg-forest py-3 font-semibold text-mint disabled:opacity-50"
            >
              Importar
            </button>
          </div>
        </div>
      )}
    </BottomSheet>
  )
}
