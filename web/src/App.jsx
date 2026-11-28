import { Navigate, Route, Routes } from "react-router-dom";
import AppLayout from "./components/AppLayout";
import ProtectedRoute from "./components/ProtectedRoute";
import AccountSettingsPage from "./pages/AccountSettingsPage";
import CategoryMasterPage from "./pages/CategoryMasterPage";
import ForgotPasswordPage from "./pages/ForgotPasswordPage";
import LoginPage from "./pages/LoginPage";
import MenuMasterPage from "./pages/MenuMasterPage";
import MenuStockPage from "./pages/MenuStockPage";
import OrderHistoryPage from "./pages/OrderHistoryPage";
import OutletMasterPage from "./pages/OutletMasterPage";
import QueueBoardPage from "./pages/QueueBoardPage";
import UserMasterPage from "./pages/UserMasterPage";
import { useAuthStore } from "./store/authStore";

// FE-05 (RBAC): halaman master data hanya admin; barista diarahkan ke antrean.
const AdminRoute = ({ children }) => {
  const user = useAuthStore((state) => state.user);

  return user?.role === "admin" ? children : <Navigate to="/" replace />;
};

const App = () => {
  return (
    <Routes>
      <Route path="/login" element={<LoginPage />} />
      <Route path="/lupa-password" element={<ForgotPasswordPage />} />
      <Route element={<ProtectedRoute />}>
        <Route element={<AppLayout />}>
          <Route path="/" element={<QueueBoardPage />} />
          <Route path="/riwayat" element={<OrderHistoryPage />} />
          <Route path="/stok-menu" element={<MenuStockPage />} />
          <Route path="/pengaturan" element={<AccountSettingsPage />} />
          <Route
            path="/master-menu"
            element={
              <AdminRoute>
                <MenuMasterPage />
              </AdminRoute>
            }
          />
          <Route
            path="/master-outlet"
            element={
              <AdminRoute>
                <OutletMasterPage />
              </AdminRoute>
            }
          />
          <Route
            path="/master-pengguna"
            element={
              <AdminRoute>
                <UserMasterPage />
              </AdminRoute>
            }
          />
          <Route
            path="/master-kategori"
            element={
              <AdminRoute>
                <CategoryMasterPage />
              </AdminRoute>
            }
          />
        </Route>
      </Route>
      <Route path="*" element={<Navigate to="/" replace />} />
    </Routes>
  );
};

export default App;
