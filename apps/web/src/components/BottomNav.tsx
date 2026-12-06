import {
  History,
  Package,
  Store,
  Wallet,
  type LucideIcon,
} from 'lucide-react'
import { NavLink } from 'react-router-dom'

const tabs: { to: string; label: string; icon: LucideIcon }[] = [
  { to: '/', label: 'Tiendas', icon: Store },
  { to: '/inventario', label: 'Inventario', icon: Package },
  { to: '/presupuesto', label: 'Presupuesto', icon: Wallet },
  { to: '/historial', label: 'Historial', icon: History },
]

export function BottomNav() {
  return (
    <nav
      className="shrink-0 border-t border-forest/10 bg-card px-2 pt-1"
      style={{ paddingBottom: 'max(8px, env(safe-area-inset-bottom))' }}
    >
      <ul className="grid grid-cols-4 gap-0">
        {tabs.map(({ to, label, icon: Icon }) => (
          <li key={to}>
            <NavLink
              to={to}
              end={to === '/'}
              className={({ isActive }) =>
                [
                  'flex flex-col items-center gap-0.5 rounded-xl px-1 py-2 text-[11px] font-medium transition-colors',
                  isActive ? 'text-forest' : 'text-forest-muted',
                ].join(' ')
              }
            >
              {({ isActive }) => (
                <>
                  <Icon
                    size={22}
                    strokeWidth={isActive ? 2.4 : 1.8}
                    className={isActive ? 'text-forest' : 'text-forest-muted'}
                  />
                  <span>{label}</span>
                </>
              )}
            </NavLink>
          </li>
        ))}
      </ul>
    </nav>
  )
}
