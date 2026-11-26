import { useEffect, useState } from "react";
import { Outlet, useLocation } from "react-router-dom";
import { Menu, Volume2, VolumeX } from "lucide-react";
import AppSidebar from "./AppSidebar";
import OutletPicker from "./OutletPicker";
import { formatClock } from "../utils/format";
import { useOrderStore } from "../store/orderStore";

const PAGE_TITLES = {
  "/": "Antrean Pesanan",
  "/stok-menu": "Stok Menu Outlet",
  "/master-menu": "Master Menu",
  "/master-outlet": "Master Outlet",
  "/master-pengguna": "Master Pengguna",
  "/master-kategori": "Master Kategori",
};

const AppLayout = () => {
  const { pathname } = useLocation();
  const [sidebarOpen, setSidebarOpen] = useState(false);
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
        <header className="flex flex-col gap-2 border-b border-base-300 bg-base-100 px-4 py-3 md:flex-row md:flex-wrap md:items-center md:gap-x-4">
          <div className="flex items-center gap-2">
            <button
              type="button"
              onClick={() => setSidebarOpen(true)}
              className="btn btn-ghost btn-sm lg:hidden"
              aria-expanded={sidebarOpen}
              aria-controls="app-sidebar"
              aria-label="Buka menu"
            >
              <Menu aria-hidden="true" size={20} />
            </button>

            <h1 className="font-display text-xl font-bold">
              {PAGE_TITLES[pathname] ?? "KopiKita"}
            </h1>
          </div>

          <div className="flex items-center gap-2 md:ml-auto">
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

            <OutletPicker />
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
