import { db } from '../db'
import type { SyncRow } from '../db/schema'
import { lineTotal } from '../lib/money'
import { getToken } from './api'
import { enqueueMutation, syncNow } from './sync'

function nowIso() {
  return new Date().toISOString()
}

function active(rows: SyncRow[]) {
  return rows.filter((r) => !r.deleted_at)
}

export async function getStores() {
  return active(await db.stores.toArray()).sort((a, b) =>
    String(a.name).localeCompare(String(b.name), 'es'),
  )
}

export async function getStore(id: string) {
  const s = await db.stores.get(id)
  return s && !s.deleted_at ? s : undefined
}

export async function getActiveLists() {
  return active(await db.shopping_lists.toArray()).filter(
    (l) => l.status === 'active' || l.status == null,
  )
}

export async function getListsForStore(storeId: string) {
  return (await getActiveLists()).filter((l) => l.store_id === storeId)
}

export async function getAllItems() {
  return active(await db.list_items.toArray())
}

export async function getItemsForList(listId: string) {
  return (await getAllItems()).filter((i) => i.shopping_list_id === listId)
}

export async function getList(id: string) {
  const l = await db.shopping_lists.get(id)
  return l && !l.deleted_at ? l : undefined
}

export async function getProducts() {
  return active(await db.products.toArray()).sort((a, b) =>
    String(a.name).localeCompare(String(b.name), 'es'),
  )
}

export async function createStore(input: {
  name: string
  location?: string
  notes?: string
}) {
  const id = crypto.randomUUID()
  const now = nowIso()
  const loc = input.location?.trim() || null
  const notes = input.notes?.trim() || null
  const row: SyncRow = {
    id,
    name: input.name.trim(),
    location: loc,
    icon: null,
    notes,
    client_updated_at: now,
    created_at: now,
    updated_at: now,
    deleted_at: null,
  }
  await db.stores.put(row)
  await enqueueMutation('stores', id, 'create', {
    name: row.name,
    location: loc,
    icon: null,
    notes,
  })
  void syncNow()
  return row
}

export async function renameStore(id: string, name: string) {
  const s = await db.stores.get(id)
  if (!s) throw new Error('Tienda no encontrada')
  const now = nowIso()
  const next: SyncRow = {
    ...s,
    name: name.trim(),
    client_updated_at: now,
    updated_at: now,
  }
  await db.stores.put(next)
  await enqueueMutation('stores', id, 'update', {
    name: next.name,
    location: next.location ?? null,
    icon: next.icon ?? null,
    notes: next.notes ?? null,
  })
  void syncNow()
}

export async function deleteStore(id: string) {
  const lists = await getListsForStore(id)
  for (const l of lists) await deleteList(l.id)
  const s = await db.stores.get(id)
  if (!s) return
  const now = nowIso()
  await db.stores.put({
    ...s,
    deleted_at: now,
    client_updated_at: now,
    updated_at: now,
  })
  await enqueueMutation('stores', id, 'delete', null)
  void syncNow()
}

export async function createList(name: string, storeId: string, icon?: string) {
  const id = crypto.randomUUID()
  const now = nowIso()
  const row: SyncRow = {
    id,
    name: name.trim(),
    status: 'active',
    notes: null,
    icon: icon ?? null,
    store_id: storeId,
    store_location: null,
    client_updated_at: now,
    created_at: now,
    updated_at: now,
    deleted_at: null,
  }
  await db.shopping_lists.put(row)
  await enqueueMutation('shopping_lists', id, 'create', {
    name: row.name,
    status: 'active',
    notes: null,
    icon: row.icon,
    store_id: storeId,
    store_location: null,
  })
  void syncNow()
  return row
}

export async function renameList(id: string, name: string) {
  const l = await db.shopping_lists.get(id)
  if (!l) throw new Error('Lista no encontrada')
  const now = nowIso()
  const next: SyncRow = {
    ...l,
    name: name.trim(),
    client_updated_at: now,
    updated_at: now,
  }
  await db.shopping_lists.put(next)
  await enqueueMutation('shopping_lists', id, 'update', {
    name: next.name,
    status: next.status,
    notes: next.notes ?? null,
    icon: next.icon ?? null,
    store_id: next.store_id ?? null,
    store_location: next.store_location ?? null,
  })
  void syncNow()
}

export async function deleteList(id: string) {
  const items = await getItemsForList(id)
  const now = nowIso()
  for (const item of items) {
    await db.list_items.put({
      ...item,
      deleted_at: now,
      client_updated_at: now,
      updated_at: now,
    })
    await enqueueMutation('list_items', item.id, 'delete', null)
  }
  const l = await db.shopping_lists.get(id)
  if (!l) return
  await db.shopping_lists.put({
    ...l,
    deleted_at: now,
    client_updated_at: now,
    updated_at: now,
  })
  await enqueueMutation('shopping_lists', id, 'delete', null)
  void syncNow()
}

export async function addItem(input: {
  listId: string
  name: string
  productId?: string | null
  unitAbbr?: string | null
  qtyPlanned?: number
  unitPrice?: number | null
  notes?: string | null
  addToCart?: boolean
}) {
  let productId = input.productId ?? null
  const name = input.name.trim()
  if (!productId) {
    const existing = (await getProducts()).find(
      (p) => String(p.name).toLowerCase() === name.toLowerCase(),
    )
    if (existing) productId = existing.id
    else {
      productId = crypto.randomUUID()
      const now = nowIso()
      const product: SyncRow = {
        id: productId,
        name,
        description: null,
        brand: null,
        barcode: null,
        category_id: null,
        unit_id: null,
        base_price: input.unitPrice ?? null,
        image_path: null,
        image_pending: 0,
        client_updated_at: now,
        created_at: now,
        updated_at: now,
        deleted_at: null,
      }
      await db.products.put(product)
      await enqueueMutation('products', productId, 'upsert', {
        name,
        description: null,
        brand: null,
        barcode: null,
        category_id: null,
        unit_id: null,
        base_price: product.base_price,
        image_path: null,
        image_pending: false,
      })
    }
  }

  const id = crypto.randomUUID()
  const now = nowIso()
  const status = input.addToCart ? 'in_cart' : 'pending'
  const qty = input.qtyPlanned ?? 1
  const row: SyncRow = {
    id,
    shopping_list_id: input.listId,
    product_id: productId,
    unit_id: null,
    unit_abbr: input.unitAbbr ?? 'un',
    name,
    qty_planned: qty,
    qty_bought: input.addToCart ? qty : null,
    unit_price: input.unitPrice ?? null,
    status,
    notes: input.notes ?? null,
    client_updated_at: now,
    created_at: now,
    updated_at: now,
    deleted_at: null,
  }
  await db.list_items.put(row)
  await enqueueMutation('list_items', id, 'create', {
    shopping_list_id: input.listId,
    product_id: productId,
    unit_id: null,
    unit_abbr: row.unit_abbr,
    name,
    qty_planned: qty,
    qty_bought: row.qty_bought,
    unit_price: row.unit_price,
    status,
    notes: row.notes,
  })
  void syncNow()
  return row
}

export async function setItemStatus(id: string, status: 'pending' | 'in_cart') {
  const item = await db.list_items.get(id)
  if (!item) return
  const now = nowIso()
  const qtyBought =
    status === 'in_cart'
      ? Number(item.qty_bought ?? item.qty_planned ?? 1)
      : item.qty_bought
  const next: SyncRow = {
    ...item,
    status,
    qty_bought: qtyBought,
    client_updated_at: now,
    updated_at: now,
  }
  await db.list_items.put(next)
  await enqueueMutation('list_items', id, 'update', {
    shopping_list_id: next.shopping_list_id,
    product_id: next.product_id,
    unit_id: next.unit_id ?? null,
    unit_abbr: next.unit_abbr,
    name: next.name,
    qty_planned: next.qty_planned,
    qty_bought: next.qty_bought,
    unit_price: next.unit_price,
    status,
    notes: next.notes ?? null,
  })
  void syncNow()
}

export async function updateItem(
  id: string,
  patch: { qtyPlanned?: number; unitPrice?: number | null; name?: string },
) {
  const item = await db.list_items.get(id)
  if (!item) return
  const now = nowIso()
  const next: SyncRow = {
    ...item,
    ...(patch.qtyPlanned != null ? { qty_planned: patch.qtyPlanned } : {}),
    ...(patch.unitPrice !== undefined ? { unit_price: patch.unitPrice } : {}),
    ...(patch.name != null ? { name: patch.name.trim() } : {}),
    client_updated_at: now,
    updated_at: now,
  }
  if (item.status === 'in_cart' && patch.qtyPlanned != null) {
    next.qty_bought = patch.qtyPlanned
  }
  await db.list_items.put(next)
  await enqueueMutation('list_items', id, 'update', {
    shopping_list_id: next.shopping_list_id,
    product_id: next.product_id,
    unit_id: next.unit_id ?? null,
    unit_abbr: next.unit_abbr,
    name: next.name,
    qty_planned: next.qty_planned,
    qty_bought: next.qty_bought,
    unit_price: next.unit_price,
    status: next.status,
    notes: next.notes ?? null,
  })
  void syncNow()
}

export async function clearCart(listId: string) {
  const items = (await getItemsForList(listId)).filter((i) => i.status === 'in_cart')
  for (const i of items) await setItemStatus(i.id, 'pending')
}

export async function finalizePurchase(listId: string) {
  const list = await getList(listId)
  if (!list) throw new Error('Lista no encontrada')
  const items = (await getItemsForList(listId)).filter((i) => i.status === 'in_cart')
  if (!items.length) throw new Error('Carrito vacío')

  let total = 0
  for (const i of items) {
    const qty = Number(i.qty_bought ?? i.qty_planned ?? 1)
    total += lineTotal(qty, i.unit_abbr as string | null, Number(i.unit_price ?? 0))
  }

  const now = nowIso()
  const historyId = crypto.randomUUID()
  const store = list.store_id ? await getStore(String(list.store_id)) : undefined
  const storeLabel =
    (store?.name as string | undefined) ??
    (list.store_location as string | undefined) ??
    null

  await db.shopping_lists.put({
    ...list,
    status: 'completed',
    client_updated_at: now,
    updated_at: now,
  })
  await enqueueMutation('shopping_lists', listId, 'update', {
    name: list.name,
    status: 'completed',
    notes: list.notes,
    icon: list.icon,
    store_id: list.store_id,
    store_location: list.store_location,
  })

  const history: SyncRow = {
    id: historyId,
    shopping_list_id: listId,
    store_location: storeLabel,
    purchased_at: now,
    total,
    budget_usd: null,
    session_spent_usd: null,
    client_updated_at: now,
    created_at: now,
    updated_at: now,
    deleted_at: null,
  }
  await db.purchase_histories.put(history)
  await enqueueMutation('purchase_histories', historyId, 'upsert', {
    shopping_list_id: listId,
    store_location: storeLabel,
    purchased_at: now,
    total,
    budget_usd: null,
    session_spent_usd: null,
  })

  for (const i of items) {
    const lineId = crypto.randomUUID()
    const qty = Number(i.qty_bought ?? i.qty_planned ?? 1)
    const unitPrice = Number(i.unit_price ?? 0)
    const line = lineTotal(qty, i.unit_abbr as string | null, unitPrice)
    const row: SyncRow = {
      id: lineId,
      purchase_history_id: historyId,
      product_id: i.product_id,
      name: i.name,
      unit_abbr: i.unit_abbr,
      quantity: qty,
      unit_price: unitPrice,
      line_total: line,
      client_updated_at: now,
      created_at: now,
      updated_at: now,
      deleted_at: null,
    }
    await db.purchase_history_items.put(row)
    await enqueueMutation('purchase_history_items', lineId, 'upsert', {
      purchase_history_id: historyId,
      product_id: i.product_id,
      name: i.name,
      unit_abbr: i.unit_abbr,
      quantity: qty,
      unit_price: unitPrice,
      line_total: line,
    })
  }

  void syncNow()
  return history
}

export async function shareStoreByEmail(storeId: string, email: string) {
  const token = getToken()
  if (!token) throw new Error('Inicia sesión para compartir')
  const base = (import.meta.env.VITE_API_URL as string).replace(/\/$/, '')
  const res = await fetch(`${base}/stores/${storeId}/share`, {
    method: 'POST',
    headers: {
      Accept: 'application/json',
      'Content-Type': 'application/json',
      Authorization: `Bearer ${token}`,
    },
    body: JSON.stringify({ email: email.trim() }),
  })
  if (!res.ok) {
    const body = await res.json().catch(() => ({}))
    throw new Error(
      (body as { message?: string }).message ?? `No se pudo compartir (${res.status})`,
    )
  }
}

export function storeBudgetKey(storeId: string) {
  return `store_budget_usd_${storeId}`
}

export function getStoreBudget(storeId: string): number | null {
  const raw = localStorage.getItem(storeBudgetKey(storeId))
  if (raw == null || raw === '') return null
  const n = Number(raw)
  return Number.isFinite(n) ? n : null
}

export function setStoreBudget(storeId: string, usd: number | null) {
  const key = storeBudgetKey(storeId)
  if (usd == null) localStorage.removeItem(key)
  else localStorage.setItem(key, String(usd))
}

export function showStoreBudgetEnabled() {
  return (
    localStorage.getItem('show_store_budget') === '1' ||
    localStorage.getItem('wicart_show_store_budget') === '1'
  )
}

export function setShowStoreBudget(on: boolean) {
  localStorage.setItem('show_store_budget', on ? '1' : '0')
  localStorage.setItem('wicart_show_store_budget', on ? '1' : '0')
}

export async function getHistoryItems(historyId: string) {
  return active(await db.purchase_history_items.toArray()).filter(
    (i) => i.purchase_history_id === historyId,
  )
}

export function storeTitle(h: SyncRow): string {
  const t = String(h.store_location ?? '').trim()
  return t || 'Compra'
}

export function sessionKey(h: SyncRow): string {
  const d = new Date(String(h.purchased_at ?? 0))
  const ms = Number.isNaN(d.getTime()) ? 0 : d.getTime()
  return `${storeTitle(h)}|${ms}`
}

export async function reuseHistory(historyId: string, listName = 'Recompra') {
  const h = await db.purchase_histories.get(historyId)
  if (!h || h.deleted_at) throw new Error('Historial no encontrado')
  const storeId = h.shopping_list_id
    ? (await getList(String(h.shopping_list_id)))?.store_id
    : null
  // Prefer store from linked list; else create orphan list without store
  let list
  if (storeId) {
    list = await createList(listName, String(storeId))
  } else {
    const id = crypto.randomUUID()
    const now = nowIso()
    list = {
      id,
      name: listName,
      status: 'active',
      notes: null,
      icon: null,
      store_id: null,
      store_location: h.store_location ?? null,
      client_updated_at: now,
      created_at: now,
      updated_at: now,
      deleted_at: null,
    } satisfies SyncRow
    await db.shopping_lists.put(list)
    await enqueueMutation('shopping_lists', id, 'create', {
      name: listName,
      status: 'active',
      notes: null,
      icon: null,
      store_id: null,
      store_location: list.store_location,
    })
  }
  const lines = await getHistoryItems(historyId)
  for (const line of lines) {
    await addItem({
      listId: list.id,
      name: String(line.name ?? 'Ítem'),
      productId: line.product_id ? String(line.product_id) : null,
      unitAbbr: line.unit_abbr ? String(line.unit_abbr) : 'un',
      qtyPlanned: Number(line.quantity ?? 1),
      unitPrice:
        line.unit_price != null ? Number(line.unit_price) : null,
    })
  }
  void syncNow()
  return list
}

export async function getCategories() {
  return active(await db.categories.toArray()).sort((a, b) =>
    String(a.name).localeCompare(String(b.name), 'es'),
  )
}

export async function upsertCategory(input: {
  id?: string
  name: string
  icon?: string | null
  color?: string | null
}) {
  const id = input.id ?? crypto.randomUUID()
  const now = nowIso()
  const existing = input.id ? await db.categories.get(id) : undefined
  const row: SyncRow = {
    ...(existing ?? {}),
    id,
    name: input.name.trim(),
    icon: input.icon ?? existing?.icon ?? 'category',
    color: input.color ?? existing?.color ?? '#244B3C',
    client_updated_at: now,
    created_at: existing?.created_at ?? now,
    updated_at: now,
    deleted_at: null,
  }
  await db.categories.put(row)
  await enqueueMutation('categories', id, existing ? 'update' : 'create', {
    name: row.name,
    icon: row.icon,
    color: row.color,
  })
  void syncNow()
  return row
}

export async function deleteCategory(id: string) {
  const c = await db.categories.get(id)
  if (!c) return
  const now = nowIso()
  await db.categories.put({
    ...c,
    deleted_at: now,
    client_updated_at: now,
    updated_at: now,
  })
  await enqueueMutation('categories', id, 'delete', null)
  void syncNow()
}

export async function upsertProduct(input: {
  id?: string
  name: string
  categoryId?: string | null
  unitAbbr?: string | null
  basePrice?: number | null
  description?: string | null
}) {
  const id = input.id ?? crypto.randomUUID()
  const now = nowIso()
  const existing = input.id ? await db.products.get(id) : undefined
  const row: SyncRow = {
    ...(existing ?? {}),
    id,
    name: input.name.trim(),
    description: input.description ?? existing?.description ?? null,
    brand: existing?.brand ?? null,
    barcode: existing?.barcode ?? null,
    category_id:
      input.categoryId !== undefined
        ? input.categoryId
        : (existing?.category_id ?? null),
    unit_id: existing?.unit_id ?? null,
    unit_abbr: input.unitAbbr ?? existing?.unit_abbr ?? 'un',
    base_price:
      input.basePrice !== undefined
        ? input.basePrice
        : (existing?.base_price ?? null),
    image_path: existing?.image_path ?? null,
    image_pending: existing?.image_pending ?? 0,
    client_updated_at: now,
    created_at: existing?.created_at ?? now,
    updated_at: now,
    deleted_at: null,
  }
  await db.products.put(row)
  await enqueueMutation('products', id, existing ? 'update' : 'upsert', {
    name: row.name,
    description: row.description,
    brand: row.brand,
    barcode: row.barcode,
    category_id: row.category_id,
    unit_id: row.unit_id,
    base_price: row.base_price,
    image_path: row.image_path,
    image_pending: false,
  })
  void syncNow()
  return row
}

export async function deleteProduct(id: string) {
  const p = await db.products.get(id)
  if (!p) return
  const now = nowIso()
  await db.products.put({
    ...p,
    deleted_at: now,
    client_updated_at: now,
    updated_at: now,
  })
  await enqueueMutation('products', id, 'delete', null)
  void syncNow()
}

export async function getBudgetMovements() {
  return (await db.budget_movements.toArray()).sort((a, b) =>
    b.createdAt.localeCompare(a.createdAt),
  )
}

export async function addBudgetMovement(title: string, amountUsd: number) {
  const row = {
    id: crypto.randomUUID(),
    title: title.trim(),
    amountUsd,
    createdAt: nowIso(),
  }
  await db.budget_movements.put(row)
  return row
}

export async function deleteBudgetMovement(id: string) {
  await db.budget_movements.delete(id)
}

export function getAllStoreBudgets(storeIds: string[]): Record<string, number> {
  const out: Record<string, number> = {}
  for (const id of storeIds) {
    const v = getStoreBudget(id)
    if (v != null && v > 0) out[id] = v
  }
  return out
}

export function sumStoreBudgets(storeIds: string[]): number {
  return Object.values(getAllStoreBudgets(storeIds)).reduce((a, b) => a + b, 0)
}

export async function getPurchaseHistories() {
  return active(await db.purchase_histories.toArray())
}
