import { NavLink, useNavigate } from "react-router-dom";
import {
  Coffee,
  LayoutGrid,
  LogOut,
  Package,
  Settings,
  Store,
  Tags,
  Users,
  X,
} from "lucide-react";
import { logout as logoutRequest } from "../services/authService";
import { useAuthStore } from "../store/authStore";

const ROLE_LABEL = { barista: "Barista", admin: "Admin" };

const NAV_ITEMS = [
  { to: "/", end: true, label: "Antrean Pesanan", icon: LayoutGrid },
  { to: "/stok-menu", label: "Stok Menu Outlet", icon: Package },
  {
    to: "/master-menu",
    label: "Master Menu",
    icon: Settings,
    adminOnly: true,
  },
  { to: "/master-outlet", label: "Outlet", icon: Store, adminOnly: true },
  { to: "/master-pengguna", label: "Pengguna", icon: Users, adminOnly: true },
  { to: "/master-kategori", label: "Kategori", icon: Tags, adminOnly: true },
];

const AppSidebar = ({ open, onClose }) => {
  const navigate = useNavigate();
  const user = useAuthStore((state) => state.user);
  const clearSession = useAuthStore((state) => state.clearSession);

  const handleLogout = async () => {
    try {
      await logoutRequest();
    } catch {
      // backend / jaringan gagal: sesi lokal tetap dibersihkan
    }
    clearSession();
    navigate("/login", { replace: true });
  };

  return (
    <aside
      id="app-sidebar"
      className={`fixed inset-y-0 left-0 z-30 flex w-64 shrink-0 flex-col gap-4 overflow-y-auto border-r border-base-300 bg-base-100 p-4 transition-transform duration-200 lg:sticky lg:top-0 lg:z-auto lg:h-svh lg:w-60 lg:translate-x-0 lg:visible ${
        open ? "visible translate-x-0" : "invisible -translate-x-full"
      }`}
    >
      <div className="flex items-center gap-2">
        <span className="flex size-9 items-center justify-center rounded-md bg-primary text-primary-content">
          <Coffee aria-hidden="true" size={20} />
        </span>
        <div>
          <p className="font-display text-lg leading-none font-bold">KopiKita</p>
          <p className="mt-1 text-xs font-semibold text-base-content/60">
            Dashboard Staf
          </p>
        </div>
        <button
          type="button"
          onClick={onClose}
          className="btn btn-ghost btn-sm ml-auto lg:hidden"
          aria-label="Tutup menu"
        >
          <X aria-hidden="true" size={18} />
        </button>
      </div>

      <nav aria-label="Navigasi utama">
        <ul className="flex flex-col gap-1">
          {NAV_ITEMS.filter(
            (item) => !item.adminOnly || user.role === "admin",
          ).map(({ to, end, label, icon: Icon }) => (
            <li key={to}>
              <NavLink
                to={to}
                end={end}
                onClick={onClose}
                className={({ isActive }) =>
                  `flex items-center gap-2 rounded-field px-3 py-2 text-sm font-semibold transition-colors ${
                    isActive
                      ? "bg-primary text-primary-content"
                      : "text-base-content/80 hover:bg-base-200"
                  }`
                }
              >
                <Icon aria-hidden="true" size={16} />
                {label}
              </NavLink>
            </li>
          ))}
        </ul>
      </nav>

      <div className="mt-auto flex flex-col gap-3 border-t border-base-300 pt-3 text-xs">
        <div className="min-w-0">
          <p className="truncate font-semibold">{user.name}</p>
          <p className="text-base-content/60">
            {ROLE_LABEL[user.role] ?? user.role}
          </p>
        </div>
        <button
          type="button"
          onClick={handleLogout}
          className="btn btn-error btn-sm w-full"
        >
          <LogOut aria-hidden="true" size={16} />
          Keluar
        </button>
      </div>
    </aside>
  );
};

export default AppSidebar;
