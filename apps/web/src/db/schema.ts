/** Synced entity names (match Laravel SyncService ENTITY_MAP). */
export type SyncEntity =
  | 'categories'
  | 'units'
  | 'products'
  | 'stores'
  | 'shopping_lists'
  | 'list_items'
  | 'purchase_histories'
  | 'purchase_history_items'

export type SyncOp = 'create' | 'update' | 'upsert' | 'delete'

/** Loose row shape — domain fields vary by entity. */
export type SyncRow = Record<string, unknown> & {
  id: string
  client_updated_at: string
  created_at?: string | null
  updated_at?: string | null
  deleted_at?: string | null
  device_id?: string | null
}

export interface OutboxRow {
  id?: number
  entity: SyncEntity
  entityId: string
  op: SyncOp
  payloadJson: string | null
  clientUpdatedAt: string
  createdAt: string
  attempts: number
  lastError: string | null
}

export interface MetaRow {
  key: string
  value: string
}
