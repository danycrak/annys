import { lazy, Suspense } from 'react'
import { Route, Routes } from 'react-router-dom'
import PublicLayout from '@/layouts/PublicLayout.jsx'
import HomePage from '@/pages/HomePage.jsx'
import CatalogPage from '@/pages/catalog/CatalogPage.jsx'
import ProductDetailPage from '@/pages/catalog/ProductDetailPage.jsx'
import NotFoundPage from '@/pages/NotFoundPage.jsx'
import Login from '@/pages/auth/Login.jsx'
import ForgotPassword from '@/pages/auth/ForgotPassword.jsx'
import ResetPassword from '@/pages/auth/ResetPassword.jsx'
import AccessDenied from '@/pages/auth/AccessDenied.jsx'
import InactiveAccount from '@/pages/auth/InactiveAccount.jsx'
import ProtectedRoute from '@/components/auth/ProtectedRoute.jsx'
import LoadingScreen from '@/components/auth/LoadingScreen.jsx'
import { IA_ACTIVA } from '@/config/funciones.js'
import { PATHS } from '@/routes/paths.js'

// Páginas internas de referencia: no aparecen en el menú y solo existen en desarrollo.
// (en el build de producción ni siquiera se incluyen).
const StyleGuidePage = import.meta.env.DEV ? lazy(() => import('@/pages/StyleGuidePage.jsx')) : null
const DiagnosticsPage = import.meta.env.DEV ? lazy(() => import('@/pages/DiagnosticsPage.jsx')) : null

// El área privada se descarga solo cuando alguien inicia sesión.
const PanelLayout = lazy(() => import('@/layouts/PanelLayout.jsx'))
const AdminDashboard = lazy(() => import('@/pages/admin/AdminDashboard.jsx'))
const TeamPage = lazy(() => import('@/pages/admin/TeamPage.jsx'))
const CategoriesPage = lazy(() => import('@/pages/admin/CategoriesPage.jsx'))
const SellerDashboard = lazy(() => import('@/pages/seller/SellerDashboard.jsx'))
const ProductsPage = lazy(() => import('@/pages/panel/ProductsPage.jsx'))
const ProductEditorPage = lazy(() => import('@/pages/panel/ProductEditorPage.jsx'))
const NewProductPage = lazy(() =>
  import('@/pages/panel/ProductEditorPage.jsx').then((m) => ({ default: m.NewProductPage })),
)
const InventoryPage = lazy(() => import('@/pages/panel/InventoryPage.jsx'))
const SalesPage = lazy(() => import('@/pages/panel/SalesPage.jsx'))
const NewSalePage = lazy(() => import('@/pages/panel/NewSalePage.jsx'))
const SaleDetailPage = lazy(() => import('@/pages/panel/SaleDetailPage.jsx'))
const ExpensesPage = lazy(() => import('@/pages/panel/ExpensesPage.jsx'))
const ReportsPage = lazy(() => import('@/pages/panel/ReportsPage.jsx'))
const ProductReportPage = lazy(() => import('@/pages/panel/ProductReportPage.jsx'))
const SellersReportPage = lazy(() => import('@/pages/admin/SellersReportPage.jsx'))
const ClosingsPage = lazy(() => import('@/pages/panel/ClosingsPage.jsx'))
const ClosingDetailPage = lazy(() => import('@/pages/panel/ClosingDetailPage.jsx'))
const AnnysAIPage = lazy(() => import('@/pages/panel/AnnysAIPage.jsx'))
const Profile = lazy(() => import('@/pages/profile/Profile.jsx'))

export default function AppRouter() {
  return (
    <Suspense fallback={<LoadingScreen />}>
      <Routes>
        {/* Públicas */}
        <Route element={<PublicLayout />}>
          <Route path={PATHS.inicio} element={<HomePage />} />
          <Route path={PATHS.catalogo} element={<CatalogPage />} />
          <Route path={PATHS.producto} element={<ProductDetailPage />} />
          {/* Páginas técnicas: solo en desarrollo (npm run dev); en la web publicada dan 404 (P11-07). */}
          {import.meta.env.DEV && <Route path={PATHS.guiaEstilo} element={<StyleGuidePage />} />}
          {import.meta.env.DEV && <Route path={PATHS.diagnostico} element={<DiagnosticsPage />} />}
          <Route path={PATHS.login} element={<Login />} />
          <Route path={PATHS.recuperarPassword} element={<ForgotPassword />} />
          <Route path={PATHS.restablecerPassword} element={<ResetPassword />} />
          <Route path={PATHS.accesoDenegado} element={<AccessDenied />} />
          <Route path={PATHS.cuentaInactiva} element={<InactiveAccount />} />
          <Route path="*" element={<NotFoundPage />} />
        </Route>

        {/* Privadas: sesión + perfil activo. La seguridad real está en RLS. */}
        <Route element={<ProtectedRoute />}>
          <Route element={<PanelLayout />}>
            <Route element={<ProtectedRoute roles={['admin']} />}>
              <Route path={PATHS.admin} element={<AdminDashboard />} />
              <Route path={PATHS.equipo} element={<TeamPage />} />
              <Route path={PATHS.categorias} element={<CategoriesPage />} />
              <Route path={PATHS.informesVendedores} element={<SellersReportPage />} />
            </Route>
            <Route element={<ProtectedRoute roles={['seller', 'admin']} />}>
              <Route path={PATHS.seller} element={<SellerDashboard />} />
              <Route path={PATHS.productos} element={<ProductsPage />} />
              <Route path={PATHS.nuevoProducto} element={<NewProductPage />} />
              <Route path={PATHS.editarProducto} element={<ProductEditorPage />} />
              <Route path={PATHS.inventario} element={<InventoryPage />} />
              <Route path={PATHS.ventas} element={<SalesPage />} />
              <Route path={PATHS.nuevaVenta} element={<NewSalePage />} />
              <Route path={PATHS.detalleVenta} element={<SaleDetailPage />} />
              <Route path={PATHS.gastos} element={<ExpensesPage />} />
              <Route path={PATHS.informes} element={<ReportsPage />} />
              <Route path={PATHS.informesProductos} element={<ProductReportPage />} />
              <Route path={PATHS.cierres} element={<ClosingsPage />} />
              {IA_ACTIVA && <Route path={PATHS.annysAI} element={<AnnysAIPage />} />}
              <Route path={PATHS.detalleCierre} element={<ClosingDetailPage />} />
            </Route>
            <Route path={PATHS.perfil} element={<Profile />} />
          </Route>
        </Route>
      </Routes>
    </Suspense>
  )
}
