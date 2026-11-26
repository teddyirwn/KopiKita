import { Navigate, Route, Routes } from "react-router-dom";
import AppLayout from "./components/AppLayout";
import ProtectedRoute from "./components/ProtectedRoute";
import LoginPage from "./pages/LoginPage";
import MenuMasterPage from "./pages/MenuMasterPage";
import MenuStockPage from "./pages/MenuStockPage";
import QueueBoardPage from "./pages/QueueBoardPage";
import { useAuthStore } from "./store/authStore";

// FE-05 (RBAC): /master-menu hanya admin; barista diarahkan kembali ke antrean.
const AdminRoute = ({ children }) => {
  const user = useAuthStore((state) => state.user);

  return user?.role === "admin" ? children : <Navigate to="/" replace />;
};

const App = () => {
  return (
    <Routes>
      <Route path="/login" element={<LoginPage />} />
      <Route element={<ProtectedRoute />}>
        <Route element={<AppLayout />}>
          <Route path="/" element={<QueueBoardPage />} />
          <Route path="/stok-menu" element={<MenuStockPage />} />
          <Route
            path="/master-menu"
            element={
              <AdminRoute>
                <MenuMasterPage />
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
