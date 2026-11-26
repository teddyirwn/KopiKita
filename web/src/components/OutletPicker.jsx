import { useOrderStore } from "../store/orderStore";

const OutletPicker = () => {
  const isBarista = useOrderStore((state) => state.isBarista);
  const outlets = useOrderStore((state) => state.outlets);
  const outletId = useOrderStore((state) => state.outletId);
  const setOutletId = useOrderStore((state) => state.setOutletId);

  if (outlets.length === 0) return null;

  return (
    <label className="min-w-0 flex-1 md:flex-none">
      <span className="sr-only">
        {isBarista ? "Outlet penugasan" : "Outlet aktif"}
      </span>
      <select
        className="select select-sm w-full md:w-auto pr-10"
        value={outletId ?? ""}
        disabled={isBarista} // barista terkunci ke outlet penugasannya (RBAC)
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

export default OutletPicker;
