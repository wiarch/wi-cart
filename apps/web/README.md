# WI-Cart Web (`apps/web`)

Vite + React + TypeScript + Tailwind CSS + Lucide + PWA. Cliente web offline-first alineado con `apps/api` (Sanctum + sync).

## Stack

- Vite 8, React 19, TypeScript
- Tailwind CSS 4 (`@tailwindcss/vite`)
- Dexie (IndexedDB) — espejo de entidades + `sync_outbox` / `sync_meta`
- `vite-plugin-pwa`
- Lucide React

## Dev

```bash
cd apps/web
cp .env.example .env   # VITE_API_URL
npm install
npm run dev
```

## Auth

UI de login/registro según `docs/sync-contract.md` (`POST /login`, `POST /register`).  
La API actual en VPS expone **Google** (`POST /auth/google`) + Sanctum; email puede responder 404 — usar **invitado** mientras tanto.

## Sync

Mutaciones locales → outbox → `POST /sync` con `device_id`, `since`, `mutations`. Contador pendiente en ícono nube del header.
