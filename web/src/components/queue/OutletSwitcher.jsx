import { useOrderStore } from "../../store/orderStore";

// Barista terkunci ke outletnya, jadi switcher hanya untuk admin.
const OutletSwitcher = () => {
  const isBarista = useOrderStore((state) => state.isBarista);
  const outlets = useOrderStore((state) => state.outlets);
  const outletId = useOrderStore((state) => state.outletId);
  const setOutletId = useOrderStore((state) => state.setOutletId);

  if (isBarista || outlets.length === 0) return null;

  return (
    <label className="mt-1.5 block">
      <span className="sr-only">Ganti outlet aktif</span>
      <select
        className="select select-sm w-full"
        value={outletId ?? ""}
        onChange={(event) => setOutletId(Number(event.target.value))}
      >
        {outlets.map((outlet) => (
          <option key={outlet.id} value={outlet.id}>
            {outlet.code} — {outlet.name}
          </option>
        ))}
      </select>
    </label>
  );
};

export default OutletSwitcher;
