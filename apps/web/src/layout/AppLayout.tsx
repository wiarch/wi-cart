import { useRef } from 'react'
import { Navigate, Outlet, useLocation } from 'react-router-dom'
import { useAuth } from '../auth/AuthContext'
import { BottomNav } from '../components/BottomNav'

type Dir = 'fade' | 'forward' | 'back'

function segments(path: string) {
  return path.split('/').filter(Boolean)
}

/** `/` and `/tiendas/*` are the same section (Tiendas tab). */
function section(path: string) {
  const first = segments(path)[0]
  return first == null ? 'tiendas' : first
}

function direction(from: string, to: string): Dir {
  if (section(from) !== section(to)) return 'fade'
  const a = segments(from).length
  const b = segments(to).length
  if (b > a) return 'forward'
  if (b < a) return 'back'
  return 'fade'
}

export function AppLayout() {
  const { ready, user } = useAuth()
  const { pathname } = useLocation()
  const nav = useRef({ path: pathname, dir: 'fade' as Dir })

  // Idempotent per pathname (safe under StrictMode double render).
  if (nav.current.path !== pathname) {
    nav.current = { path: pathname, dir: direction(nav.current.path, pathname) }
  }

  if (!ready) {
    return (
      <div className="flex flex-1 items-center justify-center bg-mint">
        <div className="h-8 w-8 animate-spin rounded-full border-2 border-forest border-t-transparent" />
      </div>
    )
  }

  if (!user) return <Navigate to="/login" replace />

  return (
    <div className="relative flex min-h-0 flex-1 flex-col overflow-hidden bg-mint">
      <div
        key={pathname}
        className={`page-enter page-enter-${nav.current.dir} relative flex min-h-0 flex-1 flex-col overflow-hidden`}
      >
        <Outlet />
      </div>
      <BottomNav />
    </div>
  )
}
