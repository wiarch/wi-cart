import { db } from '../db'
import type { SyncEntity, SyncOp, SyncRow } from '../db/schema'
import { getDeviceId, getToken, isGuest, syncAll, type SyncMutation } from './api'

const CURSOR_KEY = 'last_pull_at'
type Listener = (pending: number) => void

const listeners = new Set<Listener>()
let pendingCache = 0

function notify(n: number) {
  pendingCache = n
  listeners.forEach((l) => l(n))
}

export function subscribePending(listener: Listener): () => void {
  listeners.add(listener)
  listener(pendingCache)
  return () => {
    listeners.delete(listener)
  }
}

export async function refreshPendingCount() {
  const n = await db.sync_outbox.count()
  notify(n)
  return n
}

export async function getCursor(): Promise<string | null> {
  const row = await db.sync_meta.get(CURSOR_KEY)
  return row?.value ?? null
}

export async function setCursor(value: string) {
  await db.sync_meta.put({ key: CURSOR_KEY, value })
}

/** Coalesce one pending row per entity+id (mobile outbox behavior). */
export async function enqueueMutation(
  entity: SyncEntity,
  entityId: string,
  op: SyncOp,
  payload: Record<string, unknown> | null,
) {
  const now = new Date().toISOString()
  const existing = await db.sync_outbox
    .where('[entity+entityId]')
    .equals([entity, entityId])
    .first()

  if (existing?.id != null) {
    await db.sync_outbox.update(existing.id, {
      op,
      payloadJson: payload ? JSON.stringify(payload) : null,
      clientUpdatedAt: now,
      lastError: null,
    })
  } else {
    await db.sync_outbox.add({
      entity,
      entityId,
      op,
      payloadJson: payload ? JSON.stringify(payload) : null,
      clientUpdatedAt: now,
      createdAt: now,
      attempts: 0,
      lastError: null,
    })
  }
  await refreshPendingCount()
}

const tables = {
  categories: () => db.categories,
  units: () => db.units,
  products: () => db.products,
  stores: () => db.stores,
  shopping_lists: () => db.shopping_lists,
  list_items: () => db.list_items,
  purchase_histories: () => db.purchase_histories,
  purchase_history_items: () => db.purchase_history_items,
} as const

async function mergeChanges(changes: Record<string, Array<Record<string, unknown>>>) {
  for (const [entity, rows] of Object.entries(changes)) {
    const table = tables[entity as SyncEntity]
    if (!table || !rows?.length) continue
    const t = table()
    await db.transaction('rw', t, async () => {
      for (const raw of rows) {
        const row = raw as SyncRow
        if (!row.id) continue
        const local = await t.get(row.id)
        if (
          local?.client_updated_at &&
          row.client_updated_at &&
          local.client_updated_at > row.client_updated_at
        ) {
          continue // LWW keep local
        }
        await t.put(row)
      }
    })
  }
}

export async function syncNow(): Promise<{ ok: boolean; error?: string }> {
  if (isGuest() || !getToken()) {
    await refreshPendingCount()
    return { ok: true }
  }

  try {
    const pending = await db.sync_outbox.orderBy('id').toArray()
    const mutations: SyncMutation[] = pending.map((p) => ({
      entity: p.entity,
      id: p.entityId,
      op: p.op,
      client_updated_at: p.clientUpdatedAt,
      payload: p.payloadJson ? (JSON.parse(p.payloadJson) as Record<string, unknown>) : null,
    }))

    const since = await getCursor()
    const res = await syncAll({
      device_id: getDeviceId(),
      since,
      mutations,
    })

    const appliedIds = new Set(
      (res.applied ?? [])
        .map((a) => String(a.id ?? ''))
        .filter(Boolean),
    )
    if (appliedIds.size) {
      await db.sync_outbox
        .where('entityId')
        .anyOf([...appliedIds])
        .delete()
    } else if (mutations.length === 0) {
      // pull-only — nothing to clear
    } else {
      // Clear successfully sent batch if server applied all without listing ids
      const rejected = new Set((res.rejected ?? []).map((r) => String(r.id ?? '')))
      const toClear = pending.filter((p) => !rejected.has(p.entityId)).map((p) => p.id!)
      if (toClear.length) await db.sync_outbox.bulkDelete(toClear)
    }

    if (res.changes) await mergeChanges(res.changes)
    if (res.server_time) await setCursor(res.server_time)

    await refreshPendingCount()
    return { ok: true }
  } catch (e) {
    await refreshPendingCount()
    return { ok: false, error: e instanceof Error ? e.message : String(e) }
  }
}

export async function listActiveStores() {
  return db.stores.filter((s) => !s.deleted_at).toArray()
}

export async function listActiveProducts() {
  return db.products.filter((s) => !s.deleted_at).toArray()
}

export async function listPurchaseHistories() {
  const all = await db.purchase_histories.toArray()
  return all
    .filter((s) => !s.deleted_at)
    .sort((a, b) =>
      String(b.purchased_at ?? '').localeCompare(String(a.purchased_at ?? '')),
    )
}
