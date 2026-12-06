import {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useMemo,
  useState,
  type ReactNode,
} from 'react'
import { wipeLocalDb } from '../db'
import {
  type ApiUser,
  getToken,
  isGuest,
  login as apiLogin,
  logout as apiLogout,
  me,
  register as apiRegister,
  setGuest,
  setToken,
} from '../services/api'
import { refreshPendingCount, syncNow } from '../services/sync'

type AuthState = {
  ready: boolean
  user: ApiUser | null
  guest: boolean
  login: (email: string, password: string) => Promise<void>
  register: (name: string, email: string, password: string) => Promise<void>
  enterGuest: () => Promise<void>
  logout: () => Promise<void>
}

const AuthContext = createContext<AuthState | null>(null)

function normalizeMe(data: { user?: ApiUser } | ApiUser): ApiUser {
  if (data && typeof data === 'object' && 'user' in data && data.user) {
    return data.user
  }
  return data as ApiUser
}

export function AuthProvider({ children }: { children: ReactNode }) {
  const [ready, setReady] = useState(false)
  const [user, setUser] = useState<ApiUser | null>(null)
  const [guest, setGuestState] = useState(false)

  useEffect(() => {
    void (async () => {
      try {
        if (isGuest()) {
          setGuestState(true)
          setUser({ id: 'guest', name: 'Invitado', email: '' })
        } else if (getToken()) {
          const data = await me()
          setUser(normalizeMe(data))
          void syncNow()
        }
      } catch {
        setToken(null)
      } finally {
        await refreshPendingCount()
        setReady(true)
      }
    })()
  }, [])

  const login = useCallback(async (email: string, password: string) => {
    const res = await apiLogin(email, password)
    setGuest(false)
    setGuestState(false)
    setToken(res.token)
    setUser(res.user)
    void syncNow()
  }, [])

  const register = useCallback(
    async (name: string, email: string, password: string) => {
      const res = await apiRegister(name, email, password)
      setGuest(false)
      setGuestState(false)
      setToken(res.token)
      setUser(res.user)
      void syncNow()
    },
    [],
  )

  const enterGuest = useCallback(async () => {
    setToken(null)
    setGuest(true)
    setGuestState(true)
    setUser({ id: 'guest', name: 'Invitado', email: '' })
  }, [])

  const logout = useCallback(async () => {
    try {
      if (getToken()) await apiLogout()
    } catch {
      /* ignore network */
    }
    setToken(null)
    setGuest(false)
    setGuestState(false)
    setUser(null)
    await wipeLocalDb()
    await refreshPendingCount()
  }, [])

  const value = useMemo(
    () => ({ ready, user, guest, login, register, enterGuest, logout }),
    [ready, user, guest, login, register, enterGuest, logout],
  )

  return <AuthContext.Provider value={value}>{children}</AuthContext.Provider>
}

export function useAuth() {
  const ctx = useContext(AuthContext)
  if (!ctx) throw new Error('useAuth outside AuthProvider')
  return ctx
}
