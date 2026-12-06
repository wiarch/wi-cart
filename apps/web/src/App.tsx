import { BrowserRouter, Navigate, Route, Routes } from 'react-router-dom'
import { AuthProvider } from './auth/AuthContext'
import { LoginPage } from './auth/LoginPage'
import { RegisterPage } from './auth/RegisterPage'
import { PhoneShell } from './components/PhoneShell'
import { AppLayout } from './layout/AppLayout'
import { BudgetPage } from './pages/BudgetPage'
import { HistoryDetailPage } from './pages/HistoryDetailPage'
import { HistoryPage } from './pages/HistoryPage'
import { InventoryPage } from './pages/InventoryPage'
import { ListDetailPage } from './pages/ListDetailPage'
import { SettingsPage } from './pages/SettingsPage'
import { StoreListsPage } from './pages/StoreListsPage'
import { StoresPage } from './pages/StoresPage'
import { TicketPage } from './pages/TicketPage'
import { refreshRates } from './services/rates'

void refreshRates().catch(() => undefined)

export default function App() {
  return (
    <PhoneShell>
      <AuthProvider>
        <BrowserRouter>
          <Routes>
            <Route path="/login" element={<LoginPage />} />
            <Route path="/register" element={<RegisterPage />} />
            <Route element={<AppLayout />}>
              <Route index element={<StoresPage />} />
              <Route path="tiendas/:storeId" element={<StoreListsPage />} />
              <Route
                path="tiendas/:storeId/listas/:listId"
                element={<ListDetailPage />}
              />
              <Route path="inventario" element={<InventoryPage />} />
              <Route path="presupuesto" element={<BudgetPage />} />
              <Route path="historial" element={<HistoryPage />} />
              <Route
                path="historial/sesion/:sessionKey"
                element={<HistoryDetailPage />}
              />
              <Route
                path="historial/ticket/:historyId"
                element={<TicketPage />}
              />
              <Route path="configuracion" element={<SettingsPage />} />
            </Route>
            <Route path="*" element={<Navigate to="/" replace />} />
          </Routes>
        </BrowserRouter>
      </AuthProvider>
    </PhoneShell>
  )
}
