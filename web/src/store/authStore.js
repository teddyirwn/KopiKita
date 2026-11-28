import { create } from "zustand";
import { persist } from "zustand/middleware";

// shortcut: token disimpan di localStorage; pindah ke cookie httpOnly saat backend final
export const useAuthStore = create(
  persist(
    (set) => ({
      token: null,
      user: null,
      setSession: ({ token, user }) => set({ token, user }),
      // FE-08: sinkronkan foto/nama di header setelah perubahan profil.
      setUser: (user) => set({ user }),
      clearSession: () => set({ token: null, user: null }),
    }),
    {
      name: "kopikita.staff.session",
      // jaga-jaga localStorage lama/rusak: token tanpa user tidak boleh lolos ke dashboard
      onRehydrateStorage: () => (state) => {
        if (state?.token && !state?.user) state.clearSession();
      },
    },
  ),
);
