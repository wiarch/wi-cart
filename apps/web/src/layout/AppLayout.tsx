import { Navigate, Outlet } from 'react-router-dom'
import { useAuth } from '../auth/AuthContext'
import { BottomNav } from '../components/BottomNav'

export function AppLayout() {
  const { ready, user } = useAuth()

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
      <div className="relative flex min-h-0 flex-1 flex-col overflow-hidden">
        <Outlet />
      </div>
      <BottomNav />
    </div>
  )
}
