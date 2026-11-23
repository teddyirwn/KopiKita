import { Navigate, Route, Routes } from "react-router-dom";
import AppLayout from "./components/AppLayout";
import ProtectedRoute from "./components/ProtectedRoute";
import LoginPage from "./pages/LoginPage";
import PlaceholderPage from "./pages/PlaceholderPage";
import QueueBoardPage from "./pages/QueueBoardPage";

const App = () => {
  return (
    <Routes>
      <Route path="/login" element={<LoginPage />} />
      <Route element={<ProtectedRoute />}>
        <Route element={<AppLayout />}>
          <Route path="/" element={<QueueBoardPage />} />
          <Route
            path="/stok-menu"
            element={
              <PlaceholderPage description="Toggle 1-klik status Tersedia / Habis per menu untuk outlet aktif." />
            }
          />
          <Route
            path="/master-menu"
            element={
              <PlaceholderPage description="Manajemen menu dan kategori khusus admin (tambah, edit, hapus)." />
            }
          />
        </Route>
      </Route>
      <Route path="*" element={<Navigate to="/" replace />} />
    </Routes>
  );
};

export default App;
