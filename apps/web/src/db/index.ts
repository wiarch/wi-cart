import Dexie, { type EntityTable } from 'dexie'
import type { MetaRow, OutboxRow, SyncRow } from './schema'

/** Local-only budget extras (not synced). */
export type BudgetMovement = {
  id: string
  title: string
  amountUsd: number
  createdAt: string
}

export class WiCartDb extends Dexie {
  categories!: EntityTable<SyncRow, 'id'>
  units!: EntityTable<SyncRow, 'id'>
  products!: EntityTable<SyncRow, 'id'>
  stores!: EntityTable<SyncRow, 'id'>
  shopping_lists!: EntityTable<SyncRow, 'id'>
  list_items!: EntityTable<SyncRow, 'id'>
  purchase_histories!: EntityTable<SyncRow, 'id'>
  purchase_history_items!: EntityTable<SyncRow, 'id'>
  sync_outbox!: EntityTable<OutboxRow, 'id'>
  sync_meta!: EntityTable<MetaRow, 'key'>
  budget_movements!: EntityTable<BudgetMovement, 'id'>

  constructor() {
    super('wicart_web')
    this.version(1).stores({
      categories: 'id, deleted_at, name',
      units: 'id, deleted_at, name',
      products: 'id, deleted_at, name, category_id',
      stores: 'id, deleted_at, name',
      shopping_lists: 'id, deleted_at, store_id, status',
      list_items: 'id, deleted_at, shopping_list_id, status',
      purchase_histories: 'id, deleted_at, shopping_list_id, purchased_at',
      purchase_history_items: 'id, deleted_at, purchase_history_id',
      sync_outbox: '++id, entity, entityId, [entity+entityId]',
      sync_meta: 'key',
    })
    this.version(2).stores({
      categories: 'id, deleted_at, name',
      units: 'id, deleted_at, name',
      products: 'id, deleted_at, name, category_id',
      stores: 'id, deleted_at, name',
      shopping_lists: 'id, deleted_at, store_id, status',
      list_items: 'id, deleted_at, shopping_list_id, status',
      purchase_histories: 'id, deleted_at, shopping_list_id, purchased_at',
      purchase_history_items: 'id, deleted_at, purchase_history_id',
      sync_outbox: '++id, entity, entityId, [entity+entityId]',
      sync_meta: 'key',
      budget_movements: 'id, createdAt',
    })
  }
}

export const db = new WiCartDb()

export async function wipeLocalDb() {
  await Promise.all(db.tables.map((t) => t.clear()))
}
