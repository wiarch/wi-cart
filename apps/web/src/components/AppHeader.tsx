import {
  ArrowLeft,
  Cloud,
  CloudOff,
  Pencil,
  RefreshCw,
  Settings,
} from 'lucide-react'
import { useEffect, useState } from 'react'
import { useNavigate } from 'react-router-dom'
import { useRates } from '../hooks/useRates'
import { formatBs } from '../lib/money'
import { subscribePending, syncNow } from '../services/sync'

type Props = {
  title: string
  backTo?: string
  /** BCV rate refresh icon (Tiendas). */
  showRateSync?: boolean
  /** Edit rate icon (Presupuesto). */
  showEditRate?: boolean
  onEditRate?: () => void
  /** Cloud sync (default true). Pass false to hide. */
  showCloud?: boolean
  showSettings?: boolean
}

export function AppHeader({
  title,
  backTo,
  showRateSync = false,
  showEditRate = false,
  onEditRate,
  showCloud = true,
  showSettings = true,
}: Props) {
  const nav = useNavigate()
  const { rate, refresh } = useRates()
  const [pending, setPending] = useState(0)
  const [syncing, setSyncing] = useState(false)
  const [rateBusy, setRateBusy] = useState(false)
  const [online, setOnline] = useState(
    typeof navigator === 'undefined' ? true : navigator.onLine,
  )

  useEffect(() => {
    const unsub = subscribePending(setPending)
    return () => unsub()
  }, [])

  useEffect(() => {
    const on = () => setOnline(true)
    const off = () => setOnline(false)
    window.addEventListener('online', on)
    window.addEventListener('offline', off)
    return () => {
      window.removeEventListener('online', on)
      window.removeEventListener('offline', off)
    }
  }, [])

  async function onCloudSync() {
    setSyncing(true)
    try {
      await syncNow()
    } finally {
      setSyncing(false)
    }
  }

  async function onRateSync() {
    setRateBusy(true)
    try {
      await refresh()
    } catch {
      /* keep last */
    } finally {
      setRateBusy(false)
    }
  }

  return (
    <header className="flex shrink-0 items-center gap-1 bg-mint px-3 pb-2 pt-[max(12px,env(safe-area-inset-top))]">
      {backTo ? (
        <button
          type="button"
          onClick={() => nav(backTo)}
          className="flex h-10 w-10 items-center justify-center rounded-full text-forest"
          aria-label="Volver"
        >
          <ArrowLeft size={22} />
        </button>
      ) : null}
      <h1 className="min-w-0 flex-1 truncate px-1 text-xl font-semibold tracking-tight text-forest">
        {title}
      </h1>

      {showRateSync ? (
        <button
          type="button"
          onClick={() => void onRateSync()}
          title={
            rate != null
              ? `Sincronizar tasa BCV (${formatBs(rate)})`
              : 'Sincronizar tasa BCV'
          }
          className="flex h-10 w-10 items-center justify-center rounded-full text-forest"
        >
          <RefreshCw size={22} className={rateBusy ? 'animate-spin' : undefined} />
        </button>
      ) : null}

      {showEditRate ? (
        <button
          type="button"
          onClick={onEditRate}
          title="Editar tasa"
          className="flex h-10 w-10 items-center justify-center rounded-full text-forest"
        >
          <Pencil size={20} />
        </button>
      ) : null}

      {showCloud ? (
        <button
          type="button"
          onClick={() => void onCloudSync()}
          title={online ? (syncing ? 'Sincronizando…' : 'Sincronizar') : 'Sin conexión'}
          className="relative flex h-10 w-10 items-center justify-center rounded-full text-forest"
        >
          {syncing ? (
            <RefreshCw size={22} className="animate-spin" />
          ) : online ? (
            <Cloud size={22} />
          ) : (
            <CloudOff size={22} className="text-danger" />
          )}
          {pending > 0 ? (
            <span className="absolute right-0.5 top-0.5 flex h-4 min-w-4 items-center justify-center rounded-full bg-danger px-1 text-[10px] font-bold text-white">
              {pending > 99 ? '99+' : pending}
            </span>
          ) : null}
        </button>
      ) : null}

      {showSettings ? (
        <button
          type="button"
          onClick={() => nav('/configuracion')}
          title="Configuración"
          className="flex h-10 w-10 items-center justify-center rounded-full text-forest"
        >
          <Settings size={22} />
        </button>
      ) : null}
    </header>
  )
}
