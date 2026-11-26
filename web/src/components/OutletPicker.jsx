import { useOrderStore } from "../store/orderStore";

const OutletPicker = ({ size = "sm" }) => {
  const isBarista = useOrderStore((state) => state.isBarista);
  const outlets = useOrderStore((state) => state.outlets);
  const outletId = useOrderStore((state) => state.outletId);
  const setOutletId = useOrderStore((state) => state.setOutletId);

  if (outlets.length === 0) return null;

  return (
    <label>
      <span className="sr-only">
        {isBarista ? "Outlet penugasan" : "Outlet aktif"}
      </span>
      <select
        className={`select ${size === "sm" ? "select-sm" : ""} w-full pr-10`}
        value={outletId ?? ""}
        disabled={isBarista} // barista terkunci ke outlet penugasannya (RBAC)
        onChange={(event) => setOutletId(Number(event.target.value))}
      >
        {outlets.map((outlet) => (
          <option key={outlet.id} value={outlet.id}>
            {outlet.name}
          </option>
        ))}
      </select>
    </label>
  );
};

export default OutletPicker;
