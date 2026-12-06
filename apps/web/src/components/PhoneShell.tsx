import type { ReactNode } from 'react'

/** Mobile-first root: full bleed <768; phone frame on desktop via CSS `.app-shell`. */
export function PhoneShell({ children }: { children: ReactNode }) {
  return (
    <div className="app-shell">
      <div className="flex min-h-0 flex-1 flex-col overflow-hidden">{children}</div>
    </div>
  )
}
