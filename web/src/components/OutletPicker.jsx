import { useOrderStore } from "../store/orderStore";

const OutletPicker = () => {
  const isBarista = useOrderStore((state) => state.isBarista);
  const outlets = useOrderStore((state) => state.outlets);
  const outletId = useOrderStore((state) => state.outletId);
  const setOutletId = useOrderStore((state) => state.setOutletId);

  if (outlets.length === 0) return null;

  return (
    <label className="ml-auto">
      <span className="sr-only">
        {isBarista ? "Outlet penugasan" : "Outlet aktif"}
      </span>
      <select
        className="select select-sm max-w-64"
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
