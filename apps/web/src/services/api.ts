const TOKEN_KEY = 'wicart_token'
const DEVICE_KEY = 'wicart_device_id'
const GUEST_KEY = 'wicart_guest'

export type ApiUser = {
  id: number | string
  name: string
  email: string
  avatar_url?: string | null
  username?: string | null
}

function baseUrl() {
  const raw = import.meta.env.VITE_API_URL as string | undefined
  return (raw ?? '/api').replace(/\/$/, '')
}

export function getToken(): string | null {
  return localStorage.getItem(TOKEN_KEY)
}

export function setToken(token: string | null) {
  if (token) localStorage.setItem(TOKEN_KEY, token)
  else localStorage.removeItem(TOKEN_KEY)
}

export function isGuest(): boolean {
  return localStorage.getItem(GUEST_KEY) === '1'
}

export function setGuest(on: boolean) {
  if (on) localStorage.setItem(GUEST_KEY, '1')
  else localStorage.removeItem(GUEST_KEY)
}

export function getDeviceId(): string {
  let id = localStorage.getItem(DEVICE_KEY)
  if (!id) {
    id = crypto.randomUUID()
    localStorage.setItem(DEVICE_KEY, id)
  }
  return id
}

export class ApiError extends Error {
  status: number
  body: unknown
  constructor(status: number, message: string, body?: unknown) {
    super(message)
    this.status = status
    this.body = body
  }
}

async function request<T>(
  path: string,
  init: RequestInit = {},
  auth = true,
): Promise<T> {
  const headers = new Headers(init.headers)
  if (!headers.has('Accept')) headers.set('Accept', 'application/json')
  if (init.body && !headers.has('Content-Type')) {
    headers.set('Content-Type', 'application/json')
  }
  if (auth) {
    const token = getToken()
    if (token) headers.set('Authorization', `Bearer ${token}`)
  }

  const res = await fetch(`${baseUrl()}${path}`, { ...init, headers })
  const text = await res.text()
  let data: unknown = null
  if (text) {
    try {
      data = JSON.parse(text)
    } catch {
      data = text
    }
  }
  if (!res.ok) {
    const msg =
      typeof data === 'object' &&
      data &&
      'message' in data &&
      typeof (data as { message: unknown }).message === 'string'
        ? (data as { message: string }).message
        : `HTTP ${res.status}`
    throw new ApiError(res.status, msg, data)
  }
  return data as T
}

export type AuthResponse = { user: ApiUser; token: string }

/** Documented in sync-contract; may be absent on some deployments. */
export function login(email: string, password: string, deviceName = 'web') {
  return request<AuthResponse>(
    '/login',
    {
      method: 'POST',
      body: JSON.stringify({ email, password, device_name: deviceName }),
    },
    false,
  )
}

export function register(
  name: string,
  email: string,
  password: string,
  deviceName = 'web',
) {
  return request<AuthResponse>(
    '/register',
    {
      method: 'POST',
      body: JSON.stringify({ name, email, password, device_name: deviceName }),
    },
    false,
  )
}

export function googleAuth(idToken: string, deviceName = 'web') {
  return request<AuthResponse>(
    '/auth/google',
    {
      method: 'POST',
      body: JSON.stringify({ id_token: idToken, device_name: deviceName }),
    },
    false,
  )
}

export function logout() {
  return request<{ ok?: boolean }>('/logout', { method: 'POST' })
}

export function me() {
  return request<{ user?: ApiUser } | ApiUser>('/me')
}

export type SyncMutation = {
  entity: string
  id: string
  op: string
  client_updated_at: string
  payload?: Record<string, unknown> | null
}

export type SyncResponse = {
  server_time: string
  since?: string
  applied?: Array<Record<string, unknown>>
  rejected?: Array<Record<string, unknown>>
  changes?: Record<string, Array<Record<string, unknown>>>
}

export function syncAll(input: {
  device_id: string
  since?: string | null
  mutations: SyncMutation[]
}) {
  return request<SyncResponse>('/sync', {
    method: 'POST',
    body: JSON.stringify(input),
  })
}
