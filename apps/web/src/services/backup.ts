import { db } from '../db'
import type { SyncRow } from '../db/schema'
import { enqueueMutation, syncNow } from './sync'

const FORMAT = 'wicart-backup'
const VERSION = 1

export type BackupSelection = {
  full?: boolean
  storeId?: string | null
  listIds?: string[]
  allProducts?: boolean
  allCategories?: boolean
}

function active(rows: SyncRow[]) {
  return rows.filter((r) => !r.deleted_at)
}

export async function buildBackup(sel: BackupSelection = { full: true }) {
  const stores = active(await db.stores.toArray())
  const categories = active(await db.categories.toArray())
  const units = active(await db.units.toArray())
  const products = active(await db.products.toArray())
  const lists = active(await db.shopping_lists.toArray())
  const items = active(await db.list_items.toArray())

  let storeIds = new Set(stores.map((s) => s.id))
  let listIds = new Set(lists.map((l) => l.id))
  let categoryIds = new Set(categories.map((c) => c.id))
  let productIds = new Set(products.map((p) => p.id))

  if (!sel.full) {
    storeIds = new Set<string>()
    listIds = new Set(sel.listIds ?? [])
    if (sel.storeId) {
      storeIds.add(sel.storeId)
      for (const l of lists) {
        if (l.store_id === sel.storeId) listIds.add(l.id)
      }
    }
    for (const l of lists) {
      if (listIds.has(l.id) && l.store_id) storeIds.add(String(l.store_id))
    }
    const wantedItems = items.filter((i) => listIds.has(String(i.shopping_list_id)))
    productIds = new Set(
      wantedItems
        .map((i) => i.product_id)
        .filter(Boolean)
        .map(String),
    )
    if (sel.allProducts) productIds = new Set(products.map((p) => p.id))
    categoryIds = new Set(
      products
        .filter((p) => productIds.has(p.id))
        .map((p) => p.category_id)
        .filter(Boolean)
        .map(String),
    )
    if (sel.allCategories) categoryIds = new Set(categories.map((c) => c.id))
  }

  const doc: Record<string, unknown> = {
    format: FORMAT,
    version: VERSION,
    exported_at: new Date().toISOString(),
    stores: stores
      .filter((s) => storeIds.has(s.id))
      .map((s) => ({
        id: s.id,
        name: s.name,
        location: s.location ?? null,
        icon: s.icon ?? null,
        notes: s.notes ?? null,
      })),
    categories: categories
      .filter((c) => categoryIds.has(c.id))
      .map((c) => ({
        id: c.id,
        name: c.name,
        icon: c.icon ?? null,
        color: c.color ?? null,
      })),
    units: units.map((u) => ({
      id: u.id,
      name: u.name,
      abbreviation: u.abbreviation ?? null,
    })),
    products: products
      .filter((p) => productIds.has(p.id))
      .map((p) => ({
        id: p.id,
        name: p.name,
        description: p.description ?? null,
        brand: p.brand ?? null,
        barcode: p.barcode ?? null,
        category_id: p.category_id ?? null,
        unit_id: p.unit_id ?? null,
        base_price: p.base_price ?? null,
        image_path: p.image_path ?? null,
        local_image_path: p.local_image_path ?? null,
      })),
    shopping_lists: lists
      .filter((l) => listIds.has(l.id))
      .map((l) => ({
        id: l.id,
        name: l.name,
        status: l.status ?? 'active',
        notes: l.notes ?? null,
        icon: l.icon ?? null,
        store_id: l.store_id ?? null,
        store_location: l.store_location ?? null,
      })),
    list_items: items
      .filter((i) => listIds.has(String(i.shopping_list_id)))
      .map((i) => ({
        id: i.id,
        shopping_list_id: i.shopping_list_id,
        product_id: i.product_id ?? null,
        unit_id: i.unit_id ?? null,
        unit_abbr: i.unit_abbr ?? null,
        name: i.name,
        qty_planned: i.qty_planned ?? 1,
        qty_bought: i.qty_bought ?? null,
        unit_price: i.unit_price ?? null,
        status: i.status ?? 'pending',
        notes: i.notes ?? null,
      })),
  }

  if (sel.full !== false) {
    const histories = active(await db.purchase_histories.toArray())
    const hItems = active(await db.purchase_history_items.toArray())
    const moves = await db.budget_movements.toArray()
    doc.purchase_histories = histories.map((h) => ({
      id: h.id,
      shopping_list_id: h.shopping_list_id ?? null,
      store_location: h.store_location ?? null,
      purchased_at: h.purchased_at,
      total: h.total ?? 0,
    }))
    doc.purchase_history_items = hItems.map((i) => ({
      id: i.id,
      purchase_history_id: i.purchase_history_id,
      product_id: i.product_id ?? null,
      name: i.name,
      unit_abbr: i.unit_abbr ?? null,
      quantity: i.quantity ?? 1,
      unit_price: i.unit_price ?? 0,
      line_total: i.line_total ?? 0,
    }))
    doc.budget_movements = moves.map((m) => ({
      id: m.id,
      label: m.title,
      amount_usd: m.amountUsd,
      occurred_at: m.createdAt,
    }))
  }

  return doc
}

export function downloadJson(doc: unknown, filename: string) {
  const blob = new Blob([JSON.stringify(doc, null, 2)], {
    type: 'application/json',
  })
  const url = URL.createObjectURL(blob)
  const a = document.createElement('a')
  a.href = url
  a.download = filename
  a.click()
  URL.revokeObjectURL(url)
}

async function upsertTable(
  table: { put: (row: SyncRow) => Promise<unknown> },
  entity: string,
  rows: Array<Record<string, unknown>>,
) {
  for (const raw of rows) {
    const id = String(raw.id ?? '')
    if (!id) continue
    const now = new Date().toISOString()
    const row: SyncRow = {
      ...raw,
      id,
      client_updated_at: String(raw.client_updated_at ?? now),
      updated_at: String(raw.updated_at ?? now),
      created_at: String(raw.created_at ?? now),
      deleted_at: (raw.deleted_at as string | null) ?? null,
    }
    await table.put(row)
    await enqueueMutation(entity as never, id, 'upsert', { ...raw })
  }
}

export async function restoreBackup(doc: Record<string, unknown>) {
  if (
    doc.format != null &&
    doc.format !== FORMAT &&
    doc.format !== 'wi-cart' &&
    doc.format !== 'wicart'
  ) {
    throw new Error('Formato de respaldo no reconocido')
  }
  if (
    !doc.stores &&
    !doc.shopping_lists &&
    !doc.products &&
    !doc.list_items
  ) {
    throw new Error('Archivo vacío o inválido')
  }
  await upsertTable(db.stores, 'stores', (doc.stores as Array<Record<string, unknown>>) ?? [])
  await upsertTable(
    db.categories,
    'categories',
    (doc.categories as Array<Record<string, unknown>>) ?? [],
  )
  await upsertTable(db.units, 'units', (doc.units as Array<Record<string, unknown>>) ?? [])
  await upsertTable(
    db.products,
    'products',
    (doc.products as Array<Record<string, unknown>>) ?? [],
  )
  await upsertTable(
    db.shopping_lists,
    'shopping_lists',
    (doc.shopping_lists as Array<Record<string, unknown>>) ?? [],
  )
  await upsertTable(
    db.list_items,
    'list_items',
    (doc.list_items as Array<Record<string, unknown>>) ?? [],
  )
  await upsertTable(
    db.purchase_histories,
    'purchase_histories',
    (doc.purchase_histories as Array<Record<string, unknown>>) ?? [],
  )
  await upsertTable(
    db.purchase_history_items,
    'purchase_history_items',
    (doc.purchase_history_items as Array<Record<string, unknown>>) ?? [],
  )
  const moves = (doc.budget_movements as Array<Record<string, unknown>>) ?? []
  for (const m of moves) {
    await db.budget_movements.put({
      id: String(m.id),
      title: String(m.label ?? m.title ?? 'Movimiento'),
      amountUsd: Number(m.amount_usd ?? m.amountUsd ?? 0),
      createdAt: String(m.occurred_at ?? m.createdAt ?? new Date().toISOString()),
    })
  }
  void syncNow()
}
