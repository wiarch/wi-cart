import { ChevronRight, LogOut, RefreshCw } from 'lucide-react'
import { useEffect, useState } from 'react'
import { useNavigate } from 'react-router-dom'
import { useAuth } from '../auth/AuthContext'
import { AppHeader } from '../components/AppHeader'
import { BackupSheet } from '../components/BackupSheet'
import { ImportListSheet } from '../components/ImportListSheet'
import { useRates } from '../hooks/useRates'
import { formatBs } from '../lib/money'
import {
  getShowEur,
  getShowListGrandTotal,
  getShowStoreBudget,
  getShowTicketBs,
  setShowEur,
  setShowListGrandTotal,
  setShowStoreBudgetPref,
  setShowTicketBs,
  subscribePrefs,
} from '../services/prefs'

function PrefSwitch({
  title,
  checked,
  onChange,
}: {
  title: string
  checked: boolean
  onChange: (v: boolean) => void
}) {
  return (
    <label className="flex items-center justify-between gap-3 px-4 py-3.5">
      <span className="text-[15px] font-medium leading-snug text-forest">
        {title}
      </span>
      <input
        type="checkbox"
        role="switch"
        checked={checked}
        onChange={(e) => onChange(e.target.checked)}
        className="h-5 w-9 accent-forest"
      />
    </label>
  )
}

export function SettingsPage() {
  const { logout } = useAuth()
  const nav = useNavigate()
  const { rate, state, refresh, showEur } = useRates()
  const [, bump] = useState(0)
  const [busy, setBusy] = useState(false)
  const [importOpen, setImportOpen] = useState(false)
  const [backupOpen, setBackupOpen] = useState(false)

  useEffect(() => subscribePrefs(() => bump((n) => n + 1)), [])

  const grandTotal = getShowListGrandTotal()
  const storeBudget = getShowStoreBudget()
  const ticketBs = getShowTicketBs()
  const eurOn = getShowEur()

  const meta: string[] = []
  if (state.effectiveDate?.trim()) {
    meta.push(`Vigencia: ${state.effectiveDate}`)
  }
  if (state.fetchedAt) {
    const d = new Date(state.fetchedAt)
    if (!Number.isNaN(d.getTime())) {
      meta.push(
        `Act. ${d.toLocaleTimeString('es-VE', {
          hour: '2-digit',
          minute: '2-digit',
          hour12: false,
        })}`,
      )
    }
  }

  return (
    <div className="relative flex min-h-0 flex-1 flex-col">
      <AppHeader
        title="Configuración"
        backTo="/"
        showCloud={false}
        showSettings={false}
      />

      <div className="min-h-0 flex-1 overflow-y-auto px-4 pb-10">
        <h2 className="mb-2.5 text-base font-bold text-forest">Moneda</h2>
        <section className="rounded-2xl bg-card px-4 pb-4 pt-3 shadow-sm ring-1 ring-forest/5">
          <div className="flex items-center">
            <p className="text-sm font-semibold text-forest">Tasa BCV</p>
            <div className="flex-1" />
            <button
              type="button"
              disabled={busy}
              title="Actualizar"
              onClick={() => {
                setBusy(true)
                void refresh()
                  .catch(() => undefined)
                  .finally(() => setBusy(false))
              }}
              className="flex h-10 w-10 items-center justify-center rounded-full text-forest"
            >
              <RefreshCw size={20} className={busy ? 'animate-spin' : undefined} />
            </button>
          </div>
          <p className="mt-1 text-[22px] font-semibold leading-tight text-forest">
            {rate != null
              ? `1 USD = ${formatBs(rate)}`
              : 'USD: sin tasa (usa ↻)'}
          </p>
          {showEur ? (
            <p className="mt-1.5 text-sm text-forest-muted">
              {state.eurOfficial != null
                ? `1 EUR = ${formatBs(state.eurOfficial)}`
                : 'EUR: pendiente'}
            </p>
          ) : null}
          {meta.length ? (
            <p className="mt-2.5 text-xs text-forest-muted">
              {meta.join(' • ')}
            </p>
          ) : null}
        </section>

        <section className="mt-4 overflow-hidden rounded-2xl bg-card shadow-sm ring-1 ring-forest/5">
          <PrefSwitch
            title="Mostrar total general de la lista"
            checked={grandTotal}
            onChange={setShowListGrandTotal}
          />
          <div className="mx-4 border-t border-forest/8" />
          <PrefSwitch
            title="Mostrar presupuesto junto al carrito"
            checked={storeBudget}
            onChange={setShowStoreBudgetPref}
          />
          <div className="mx-4 border-t border-forest/8" />
          <PrefSwitch
            title="Mostrar Bs en tickets"
            checked={ticketBs}
            onChange={setShowTicketBs}
          />
          <div className="mx-4 border-t border-forest/8" />
          <PrefSwitch
            title="Incluir tasa Euro (BCV)"
            checked={eurOn}
            onChange={setShowEur}
          />
        </section>

        <section className="mt-4 overflow-hidden rounded-2xl bg-card shadow-sm ring-1 ring-forest/5">
          <p className="px-4 pb-1 pt-3.5 text-[11px] font-bold tracking-wide text-forest-muted">
            DATOS Y RESPALDO
          </p>
          <button
            type="button"
            onClick={() => setImportOpen(true)}
            className="flex w-full items-center gap-3 px-4 py-3.5 text-left"
          >
            <span className="min-w-0 flex-1 font-semibold text-forest">
              Importar lista
            </span>
            <ChevronRight size={18} className="text-forest-muted" />
          </button>
          <div className="ml-4 border-t border-forest/8" />
          <button
            type="button"
            onClick={() => setBackupOpen(true)}
            className="flex w-full items-center gap-3 px-4 py-3.5 text-left"
          >
            <span className="min-w-0 flex-1 font-semibold text-forest">
              Exportar y respaldar datos
            </span>
            <ChevronRight size={18} className="text-forest-muted" />
          </button>
        </section>

        <button
          type="button"
          className="mt-7 flex w-full items-center justify-center gap-2.5 rounded-2xl bg-card py-4 shadow-sm ring-1 ring-forest/5"
          onClick={() =>
            void logout().then(() => nav('/login', { replace: true }))
          }
        >
          <LogOut size={20} className="text-danger" />
          <span className="font-semibold text-danger">Cerrar sesión</span>
        </button>
      </div>

      <ImportListSheet
        open={importOpen}
        onClose={() => setImportOpen(false)}
      />
      <BackupSheet open={backupOpen} onClose={() => setBackupOpen(false)} />
    </div>
  )
}
