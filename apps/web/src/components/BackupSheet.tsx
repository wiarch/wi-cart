import { useMemo, useRef, useState } from 'react'
import { useLiveQuery } from '../hooks/useLiveQuery'
import {
  buildBackup,
  downloadJson,
  restoreBackup,
  type BackupSelection,
} from '../services/backup'
import { getActiveLists, getStores } from '../services/repo'
import { BottomSheet } from './BottomSheet'

type Props = {
  open: boolean
  onClose: () => void
}

function stamp() {
  const n = new Date()
  const two = (v: number) => String(v).padStart(2, '0')
  return `wi-cart-${n.getFullYear()}-${two(n.getMonth() + 1)}-${two(n.getDate())}`
}

export function BackupSheet({ open, onClose }: Props) {
  const stores = useLiveQuery(() => getStores(), [open]) ?? []
  const lists = useLiveQuery(() => getActiveLists(), [open]) ?? []
  const fileRef = useRef<HTMLInputElement>(null)

  const [includeStore, setIncludeStore] = useState(false)
  const [storeId, setStoreId] = useState<string>('')
  const [listIds, setListIds] = useState<Set<string>>(new Set())
  const [allProducts, setAllProducts] = useState(false)
  const [allCategories, setAllCategories] = useState(false)
  const [busy, setBusy] = useState(false)
  const [msg, setMsg] = useState<string | null>(null)

  const canExport = useMemo(
    () =>
      (includeStore && !!storeId) ||
      listIds.size > 0 ||
      allProducts ||
      allCategories,
    [includeStore, storeId, listIds, allProducts, allCategories],
  )

  function selection(): BackupSelection {
    return {
      full: false,
      storeId: includeStore ? storeId || null : null,
      listIds: [...listIds],
      allProducts,
      allCategories,
    }
  }

  async function exportWiCart() {
    setBusy(true)
    setMsg(null)
    try {
      const doc = await buildBackup({ full: true })
      downloadJson(doc, `${stamp()}.wicart`)
      setMsg('Respaldo wi-cart descargado')
    } catch (e) {
      setMsg(e instanceof Error ? e.message : String(e))
    } finally {
      setBusy(false)
    }
  }

  async function exportSelected() {
    if (!canExport) return
    setBusy(true)
    setMsg(null)
    try {
      const doc = await buildBackup(selection())
      downloadJson(doc, `${stamp()}.json`)
      setMsg('Respaldo JSON descargado')
    } catch (e) {
      setMsg(e instanceof Error ? e.message : String(e))
    } finally {
      setBusy(false)
    }
  }

  async function onFile(file: File) {
    setBusy(true)
    setMsg(null)
    try {
      const text = await file.text()
      const doc = JSON.parse(text) as Record<string, unknown>
      await restoreBackup(doc)
      setMsg('Respaldo restaurado')
    } catch (e) {
      setMsg(
        e instanceof Error
          ? `No se pudo restaurar: ${e.message}`
          : 'No se pudo restaurar',
      )
    } finally {
      setBusy(false)
      if (fileRef.current) fileRef.current.value = ''
    }
  }

  function toggleList(id: string, on: boolean) {
    setListIds((prev) => {
      const next = new Set(prev)
      if (on) next.add(id)
      else next.delete(id)
      return next
    })
  }

  return (
    <BottomSheet
      open={open}
      onClose={onClose}
      title="Exportar y respaldar datos"
      subtitle="Elige qué incluir. Puedes combinar las opciones."
    >
      <div className="flex flex-col gap-1 pb-4">
        <label className="flex items-start gap-3 py-2">
          <input
            type="checkbox"
            checked={includeStore}
            disabled={busy}
            onChange={(e) => setIncludeStore(e.target.checked)}
            className="mt-1"
          />
          <span>
            <span className="block font-semibold text-forest">
              Una tienda completa
            </span>
            <span className="text-xs text-forest-muted">
              La tienda, sus listas y sus productos
            </span>
          </span>
        </label>
        {includeStore ? (
          <select
            value={storeId}
            onChange={(e) => setStoreId(e.target.value)}
            className="mb-2 rounded-2xl bg-field px-3 py-2.5 text-sm text-forest outline-none"
          >
            <option value="">Elegir tienda…</option>
            {stores.map((s) => (
              <option key={s.id} value={s.id}>
                {String(s.name)}
              </option>
            ))}
          </select>
        ) : null}

        <div className="my-1 border-t border-forest/10" />
        <p className="pt-2 text-sm font-semibold text-forest">
          Listas específicas
        </p>
        {lists.length === 0 ? (
          <p className="py-2 text-sm text-forest-muted">Sin listas</p>
        ) : (
          <div className="max-h-40 overflow-y-auto">
            {lists.map((l) => (
              <label
                key={l.id}
                className="flex items-center gap-3 py-1.5 text-sm text-forest"
              >
                <input
                  type="checkbox"
                  checked={listIds.has(l.id)}
                  disabled={busy}
                  onChange={(e) => toggleList(l.id, e.target.checked)}
                />
                <span className="truncate">{String(l.name)}</span>
              </label>
            ))}
          </div>
        )}

        <div className="my-1 border-t border-forest/10" />
        <label className="flex items-center gap-3 py-2 text-sm font-semibold text-forest">
          <input
            type="checkbox"
            checked={allProducts}
            disabled={busy}
            onChange={(e) => setAllProducts(e.target.checked)}
          />
          Todos los productos
        </label>
        <label className="flex items-center gap-3 py-2 text-sm font-semibold text-forest">
          <input
            type="checkbox"
            checked={allCategories}
            disabled={busy}
            onChange={(e) => setAllCategories(e.target.checked)}
          />
          Todas las categorías
        </label>

        {msg ? (
          <p className="py-1 text-center text-sm text-forest-muted">{msg}</p>
        ) : null}

        <button
          type="button"
          disabled={busy}
          onClick={() => void exportWiCart()}
          className="mt-3 rounded-full bg-forest py-3 font-semibold text-mint disabled:opacity-50"
        >
          Exportar como wi-cart
        </button>
        <button
          type="button"
          disabled={busy || !canExport}
          onClick={() => void exportSelected()}
          className="rounded-full bg-card py-3 font-semibold text-forest ring-1 ring-forest/20 disabled:opacity-50"
        >
          Exportar respaldo
        </button>
        <button
          type="button"
          disabled={busy}
          onClick={() => fileRef.current?.click()}
          className="rounded-full bg-card py-3 font-semibold text-forest ring-1 ring-forest/20 disabled:opacity-50"
        >
          Restaurar respaldo
        </button>
        <input
          ref={fileRef}
          type="file"
          accept=".wicart,.json,application/json"
          className="hidden"
          onChange={(e) => {
            const f = e.target.files?.[0]
            if (f) void onFile(f)
          }}
        />
      </div>
    </BottomSheet>
  )
}
