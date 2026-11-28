import { useEffect, useState } from "react";
import { Link, Outlet, useLocation } from "react-router-dom";
import { Menu, Volume2, VolumeX } from "lucide-react";
import AppSidebar from "./AppSidebar";
import UserAvatar from "./UserAvatar";
import { formatClock } from "../utils/format";
import { useAuthStore } from "../store/authStore";
import { useOrderStore } from "../store/orderStore";

const PAGE_TITLES = {
  "/": "Antrean Pesanan",
  "/riwayat": "Riwayat Pesanan",
  "/stok-menu": "Stok Menu Outlet",
  "/master-menu": "Manajemen Menu",
  "/master-outlet": "Manajemen Outlet",
  "/master-pengguna": "Manajemen Pengguna",
  "/master-kategori": "Manajemen Kategori",
  "/pengaturan": "Pengaturan Akun",
};

const AppLayout = () => {
  const { pathname } = useLocation();
  const [sidebarOpen, setSidebarOpen] = useState(false);
  const user = useAuthStore((state) => state.user);
  const initOutlet = useOrderStore((state) => state.initOutlet);
  const lastSyncedAt = useOrderStore((state) => state.lastSyncedAt);
  const muted = useOrderStore((state) => state.muted);
  const toggleMute = useOrderStore((state) => state.toggleMute);

  useEffect(() => {
    initOutlet();
  }, [initOutlet]);

  return (
    <div className="flex min-h-screen bg-base-300 lg:flex-row">
      <AppSidebar open={sidebarOpen} onClose={() => setSidebarOpen(false)} />
      {sidebarOpen && (
        <div
          className="fixed inset-0 z-20 bg-neutral/40 lg:hidden"
          onClick={() => setSidebarOpen(false)}
          aria-hidden="true"
        />
      )}

      <div className="flex min-w-0 flex-1 flex-col">
        <header className="flex min-h-14 items-center gap-2 border-b border-base-300 bg-base-100 px-4">
          <div className="flex h-14 min-w-0 flex-1 items-center gap-2">
            <button
              type="button"
              onClick={() => setSidebarOpen(true)}
              className="btn btn-ghost btn-sm shrink-0 lg:hidden"
              aria-expanded={sidebarOpen}
              aria-controls="app-sidebar"
              aria-label="Buka menu"
            >
              <Menu aria-hidden="true" size={20} />
            </button>

            <h1 className="truncate font-display text-xl font-bold">
              {PAGE_TITLES[pathname] ?? "KopiKita"}
            </h1>
          </div>

          <div className="flex items-center gap-2">
            {/* Stok sinkron & mute hanya relevan untuk polling antrean ("/"). */}
            {pathname === "/" && (
              <div className="hidden items-center gap-2 md:flex">
                <p className="text-xs text-base-content/60">
                  Diperbarui{" "}
                  <span className="font-mono tabular-nums">
                    {formatClock(lastSyncedAt)}
                  </span>
                </p>
                <button
                  type="button"
                  onClick={toggleMute}
                  className="btn btn-ghost btn-sm"
                  aria-pressed={muted}
                  aria-label={
                    muted
                      ? "Nyalakan suara pesanan baru"
                      : "Bisukan suara pesanan baru"
                  }
                >
                  {muted ? (
                    <VolumeX aria-hidden="true" size={18} />
                  ) : (
                    <Volume2 aria-hidden="true" size={18} />
                  )}
                </button>
              </div>
            )}

            {/* FE-08: menu avatar -> halaman pengaturan akun. */}
            <Link
              to="/pengaturan"
              aria-label="Pengaturan akun"
              className="rounded-full outline-offset-2 focus-visible:outline-2 focus-visible:outline-primary"
            >
              <UserAvatar user={user} size="sm" />
            </Link>
          </div>
        </header>

        <main className="flex-1 p-4">
          <Outlet />
        </main>
      </div>
    </div>
  );
};

export default AppLayout;
