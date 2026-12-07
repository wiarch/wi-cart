import { useState, type FormEvent } from 'react'
import { Link, Navigate, useNavigate } from 'react-router-dom'
import { useAuth } from './AuthContext'
import { ApiError } from '../services/api'

export function LoginPage() {
  const { user, ready, login, enterGuest } = useAuth()
  const nav = useNavigate()
  const [email, setEmail] = useState('')
  const [password, setPassword] = useState('')
  const [busy, setBusy] = useState(false)
  const [error, setError] = useState<string | null>(null)

  if (ready && user) return <Navigate to="/" replace />

  async function onSubmit(e: FormEvent) {
    e.preventDefault()
    setBusy(true)
    setError(null)
    try {
      await login(email.trim(), password)
      nav('/', { replace: true })
    } catch (err) {
      if (err instanceof ApiError && err.status === 404) {
        setError(
          'Login email no está activo en este API. Usa invitado o Google en la app móvil.',
        )
      } else {
        setError(err instanceof Error ? err.message : 'No se pudo iniciar sesión')
      }
    } finally {
      setBusy(false)
    }
  }

  return (
    <div className="flex min-h-0 flex-1 flex-col overflow-y-auto bg-mint px-6 pb-8 pt-[max(24px,env(safe-area-inset-top))]">
      <div className="mx-auto mt-10 flex w-full max-w-sm flex-col items-center text-center">
        <div className="mb-4 flex h-16 w-16 items-center justify-center rounded-2xl bg-card shadow-sm">
          <span className="text-2xl font-bold text-forest">W</span>
        </div>
        <h1 className="text-2xl font-bold text-forest">wi-cart</h1>
        <p className="mt-1 text-sm text-forest-muted">
          Listas y presupuesto, en el celular
        </p>
      </div>

      <form
        onSubmit={(e) => void onSubmit(e)}
        className="mx-auto mt-10 flex w-full max-w-sm flex-col gap-3"
      >
        <label className="block text-left text-sm font-medium text-forest">
          Email
          <input
            type="email"
            required
            autoComplete="email"
            value={email}
            onChange={(e) => setEmail(e.target.value)}
            className="mt-1 w-full rounded-2xl border-0 bg-card px-4 py-3 text-forest outline-none ring-1 ring-forest/10 focus:ring-2 focus:ring-forest/30"
          />
        </label>
        <label className="block text-left text-sm font-medium text-forest">
          Contraseña
          <input
            type="password"
            required
            autoComplete="current-password"
            value={password}
            onChange={(e) => setPassword(e.target.value)}
            className="mt-1 w-full rounded-2xl border-0 bg-card px-4 py-3 text-forest outline-none ring-1 ring-forest/10 focus:ring-2 focus:ring-forest/30"
          />
        </label>
        {error ? <p className="text-sm text-danger">{error}</p> : null}
        <button
          type="submit"
          disabled={busy}
          className="mt-2 rounded-full bg-forest py-3.5 text-base font-semibold text-mint disabled:opacity-60"
        >
          {busy ? 'Entrando…' : 'Iniciar sesión'}
        </button>
      </form>

      <div className="mx-auto mt-4 flex w-full max-w-sm flex-col gap-3">
        <button
          type="button"
          disabled={busy}
          onClick={() => void enterGuest().then(() => nav('/', { replace: true }))}
          className="rounded-full bg-card py-3.5 text-base font-semibold text-forest ring-1 ring-forest/10"
        >
          Entrar como invitado
        </button>
        <p className="text-center text-sm text-forest-muted">
          ¿No tienes cuenta?{' '}
          <Link to="/register" className="font-semibold text-forest underline">
            Regístrate
          </Link>
        </p>
      </div>
    </div>
  )
}
