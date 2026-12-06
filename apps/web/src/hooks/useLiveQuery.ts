import { useEffect, useState } from 'react'

/** Lightweight poll while Dexie liveQuery isn't wired. */
export function useLiveQuery<T>(loader: () => Promise<T>, deps: unknown[] = [], ms = 800) {
  const [data, setData] = useState<T | null>(null)

  useEffect(() => {
    let cancelled = false
    const run = () => {
      void loader().then((v) => {
        if (!cancelled) setData(v)
      })
    }
    run()
    const id = window.setInterval(run, ms)
    return () => {
      cancelled = true
      window.clearInterval(id)
    }
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, deps)

  return data
}
