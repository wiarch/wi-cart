const listeners = new Set<() => void>()

function notify() {
  listeners.forEach((l) => l())
}

export function subscribePrefs(listener: () => void) {
  listeners.add(listener)
  return () => {
    listeners.delete(listener)
  }
}

function getBool(key: string) {
  const v = localStorage.getItem(key)
  return v === '1' || v === 'true'
}

function setBool(key: string, on: boolean) {
  localStorage.setItem(key, on ? '1' : '0')
  notify()
}

export function getShowListGrandTotal() {
  return getBool('show_list_grand_total')
}
export function setShowListGrandTotal(on: boolean) {
  setBool('show_list_grand_total', on)
}

export function getShowStoreBudget() {
  return getBool('show_store_budget') || getBool('wicart_show_store_budget')
}
export function setShowStoreBudgetPref(on: boolean) {
  setBool('show_store_budget', on)
  setBool('wicart_show_store_budget', on)
}

export function getShowTicketBs() {
  return getBool('show_ticket_bs')
}
export function setShowTicketBs(on: boolean) {
  setBool('show_ticket_bs', on)
}

export function getShowEur() {
  return getBool('bcv_show_eur')
}
export function setShowEur(on: boolean) {
  setBool('bcv_show_eur', on)
}
