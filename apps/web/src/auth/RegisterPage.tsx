import { useState, type FormEvent } from 'react'
import { Link, Navigate, useNavigate } from 'react-router-dom'
import { ApiError } from '../services/api'
import { useAuth } from './AuthContext'

export function RegisterPage() {
  const { user, ready, register } = useAuth()
  const nav = useNavigate()
  const [name, setName] = useState('')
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
      await register(name.trim(), email.trim(), password)
      nav('/', { replace: true })
    } catch (err) {
      if (err instanceof ApiError && err.status === 404) {
        setError(
          'Registro email no está activo en este API. Usa invitado por ahora.',
        )
      } else {
        setError(err instanceof Error ? err.message : 'No se pudo registrar')
      }
    } finally {
      setBusy(false)
    }
  }

  return (
    <div className="flex min-h-0 flex-1 flex-col overflow-y-auto bg-mint px-6 pb-8 pt-[max(24px,env(safe-area-inset-top))]">
      <div className="mx-auto mt-8 w-full max-w-sm">
        <h1 className="text-2xl font-bold text-forest">Crear cuenta</h1>
        <p className="mt-1 text-sm text-forest-muted">
          Misma estética y sync que la app móvil
        </p>
      </div>

      <form
        onSubmit={(e) => void onSubmit(e)}
        className="mx-auto mt-8 flex w-full max-w-sm flex-col gap-3"
      >
        <label className="block text-left text-sm font-medium text-forest">
          Nombre
          <input
            required
            value={name}
            onChange={(e) => setName(e.target.value)}
            className="mt-1 w-full rounded-2xl border-0 bg-card px-4 py-3 text-forest outline-none ring-1 ring-forest/10 focus:ring-2 focus:ring-forest/30"
          />
        </label>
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
            minLength={8}
            autoComplete="new-password"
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
          {busy ? 'Creando…' : 'Registrarse'}
        </button>
      </form>

      <p className="mx-auto mt-6 text-center text-sm text-forest-muted">
        ¿Ya tienes cuenta?{' '}
        <Link to="/login" className="font-semibold text-forest underline">
          Inicia sesión
        </Link>
      </p>
    </div>
  )
}
