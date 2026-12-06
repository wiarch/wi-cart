import { useEffect, useState } from 'react'
import { useRates } from '../hooks/useRates'
import { formatBs } from '../lib/money'
import { setManualUsd } from '../services/rates'
import { BottomSheet } from './BottomSheet'

type Props = {
  open: boolean
  onClose: () => void
}

export function RateSheet({ open, onClose }: Props) {
  const { rate, state, refresh } = useRates()
  const [input, setInput] = useState('')
  const [busy, setBusy] = useState(false)

  useEffect(() => {
    if (open) setInput(rate != null ? String(Math.round(rate * 100) / 100) : '')
  }, [open, rate])

  return (
    <BottomSheet
      open={open}
      onClose={onClose}
      title="Tasa de cambio"
      subtitle="USD → Bs (BCV)"
    >
      <div className="flex flex-col gap-3 pb-2">
        <div className="rounded-2xl bg-field px-4 py-3">
          <p className="text-xs font-semibold text-forest-muted">Tasa oficial BCV</p>
          <p className="mt-1 text-lg font-bold text-forest">
            {state.usdOfficial != null ? formatBs(state.usdOfficial) : '—'}
          </p>
          {state.effectiveDate ? (
            <p className="text-xs text-forest-muted">Vigencia: {state.effectiveDate}</p>
          ) : null}
        </div>
        <label className="text-sm font-medium text-forest">
          Tasa en Bs
          <input
            type="number"
            step="any"
            min={0}
            value={input}
            onChange={(e) => setInput(e.target.value)}
            className="mt-1 w-full rounded-2xl bg-field px-4 py-3 text-forest outline-none ring-1 ring-forest/10"
          />
        </label>
        <button
          type="button"
          disabled={busy}
          className="rounded-full bg-card py-3 font-semibold text-forest ring-1 ring-forest/15 disabled:opacity-50"
          onClick={() => {
            setBusy(true)
            void refresh()
              .then(() => {
                setManualUsd(null)
              })
              .finally(() => setBusy(false))
          }}
        >
          Usar BCV
        </button>
        <button
          type="button"
          disabled={busy || !input.trim()}
          className="rounded-full bg-forest py-3.5 font-semibold text-mint disabled:opacity-50"
          onClick={() => {
            const v = Number(input)
            if (!Number.isFinite(v) || v <= 0) return
            setManualUsd(v)
            onClose()
          }}
        >
          Guardar tasa
        </button>
      </div>
    </BottomSheet>
  )
}
