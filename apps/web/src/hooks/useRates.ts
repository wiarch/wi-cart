import { useEffect, useState } from 'react'
import {
  getRates,
  refreshRates,
  subscribeRates,
  toBs,
  toEur,
  usdToBs,
} from '../services/rates'
import {
  getShowEur,
  getShowTicketBs,
  subscribePrefs,
} from '../services/prefs'

export function useRates() {
  const [, bump] = useState(0)
  useEffect(() => {
    const a = subscribeRates(() => bump((n) => n + 1))
    const b = subscribePrefs(() => bump((n) => n + 1))
    return () => {
      a()
      b()
    }
  }, [])
  return {
    rate: usdToBs(),
    state: getRates(),
    toBs,
    toEur,
    showTicketBs: getShowTicketBs(),
    showEur: getShowEur(),
    refresh: refreshRates,
  }
}
