import { useNavigate } from "react-router-dom";
import { LogOut } from "lucide-react";
import { api } from "../lib/api";
import { useAuthStore } from "../store/authStore";

const ROLE_LABEL = { barista: "Barista", admin: "Admin" };

const HomePage = () => {
  const user = useAuthStore((state) => state.user);
  const clearSession = useAuthStore((state) => state.clearSession);
  const navigate = useNavigate();

  const handleLogout = async () => {
    try {
      await api.post("/auth/logout");
    } catch {
      // mock tidak mencabut token; sesi lokal tetap dibersihkan
    }
    clearSession();
    navigate("/login", { replace: true });
  };

  return (
    <main className="flex min-h-screen items-center justify-center bg-base-300 p-4">
      <section className="w-full max-w-sm rounded-box bg-base-100 p-6 text-center shadow-[var(--kk-shadow-card)]">
        <p className="text-sm font-semibold text-base-content/70">
          {ROLE_LABEL[user.role] ?? user.role}
        </p>
        <h1 className="font-display text-2xl font-bold text-base-content">
          {user.name}
        </h1>
        <p className="mt-1 text-sm text-base-content/70">
          {user.outlet_id ? `Outlet #${user.outlet_id}` : "Semua outlet"}
        </p>

        <button
          type="button"
          onClick={handleLogout}
          className="btn btn-secondary btn-lg mt-6 w-full"
        >
          <LogOut aria-hidden="true" size={18} />
          Keluar
        </button>

        <p className="mt-6 text-xs text-base-content/60">
          Papan antrean pesanan menyusul di FE-02.
        </p>
      </section>
    </main>
  );
};

export default HomePage;
