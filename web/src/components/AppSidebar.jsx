import { NavLink, useNavigate } from "react-router-dom";
import {
  ClipboardList,
  History,
  LogOut,
  PackageCheck,
  Store,
  Tags,
  UserCog,
  Users,
  UtensilsCrossed,
  X,
} from "lucide-react";
import { logout as logoutRequest } from "../services/authService";
import { useAuthStore } from "../store/authStore";
import UserAvatar from "./UserAvatar";

const ROLE_LABEL = { barista: "Barista", admin: "Admin" };

const NAV_ITEMS = [
  { to: "/", end: true, label: "Antrean Pesanan", icon: ClipboardList },
  { to: "/riwayat", label: "Riwayat Pesanan", icon: History },
  { to: "/stok-menu", label: "Stok Menu Outlet", icon: PackageCheck },
  {
    to: "/master-menu",
    label: "Manajemen Menu",
    icon: UtensilsCrossed,
    adminOnly: true,
  },
  { to: "/master-outlet", label: "Manajemen Outlet", icon: Store, adminOnly: true },
  {
    to: "/master-pengguna",
    label: "Manajemen Pengguna",
    icon: Users,
    adminOnly: true,
  },
  {
    to: "/master-kategori",
    label: "Manajemen Kategori",
    icon: Tags,
    adminOnly: true,
  },
  // FE-08: pengaturan akun semua role, diakses dari sidebar.
  { to: "/pengaturan", label: "Pengaturan Akun", icon: UserCog },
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
      className={`fixed inset-y-0 left-0 z-30 flex w-64 shrink-0 flex-col gap-4 overflow-y-auto border-r border-base-300 bg-base-100 p-4 pt-0 transition-transform duration-200 lg:sticky lg:top-0 lg:z-auto lg:h-svh lg:w-60 lg:translate-x-0 lg:visible ${
        open ? "visible translate-x-0" : "invisible -translate-x-full"
      }`}
    >
      <div className="-mx-4 flex h-14 items-center gap-2 border-b border-base-300 px-4">
        <img
          src="/logo.png"
          alt="Logo KopiKita"
          className="size-6 shrink-0 object-contain"
        />
        <p className="font-display text-xl leading-none font-bold">KopiKita</p>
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
        <div className="flex min-w-0 items-center gap-2">
          <UserAvatar user={user} size="sm" />
          <div className="min-w-0">
            <p className="truncate font-semibold">{user.name}</p>
            <p className="text-base-content/60">
              {ROLE_LABEL[user.role] ?? user.role}
            </p>
          </div>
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
