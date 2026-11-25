import { useCallback, useState } from "react";
import { Image as ImageIcon, TriangleAlert } from "lucide-react";

const initialForm = (menu, defaultCode) =>
  menu
    ? {
        code: menu.code ?? "",
        name: menu.name ?? "",
        category_id: String(menu.category?.id ?? ""),
        base_price: String(menu.base_price ?? ""),
        description: menu.description ?? "",
        image_url: menu.image_url ?? "",
      }
    : {
        code: defaultCode,
        name: "",
        category_id: "",
        base_price: "",
        description: "",
        image_url: "",
      };

// FR-W05 / BR-05: form tambah & edit master menu (khusus admin).
// Hanya di-mount saat terbuka, jadi state form selalu segar tanpa effect.
const MenuFormDialog = ({
  open,
  menu,
  defaultCode,
  categories,
  pending,
  onClose,
  onSubmit,
}) => {
  if (!open) return null;

  return (
    <MenuFormBody
      menu={menu}
      defaultCode={defaultCode}
      categories={categories}
      pending={pending}
      onClose={onClose}
      onSubmit={onSubmit}
    />
  );
};

const MenuFormBody = ({
  menu,
  defaultCode,
  categories,
  pending,
  onClose,
  onSubmit,
}) => {
  const [form, setForm] = useState(() => initialForm(menu, defaultCode));
  const [brokenImage, setBrokenImage] = useState(false);

  // Elemen <dialog> baru dibuat saat mount -> tampilkan sebagai modal di top layer.
  const dialogRef = useCallback((node) => {
    if (node && !node.open) node.showModal();
  }, []);

  const setField = (key) => (event) => {
    const { value } = event.target;
    setForm((prev) => ({ ...prev, [key]: value }));
  };

  const handleSubmit = (event) => {
    event.preventDefault();
    onSubmit({
      code: form.code.trim(),
      name: form.name.trim(),
      category_id: Number(form.category_id),
      base_price: Number(form.base_price),
      description: form.description.trim() || null,
      image_url: form.image_url.trim() || null,
    });
  };

  const showPreview = form.image_url.trim() !== "" && !brokenImage;

  return (
    <dialog
      ref={dialogRef}
      className="modal"
      aria-labelledby="menu-form-title"
      onClose={onClose}
      onClick={(event) => {
        // Klik area gelap di luar modal-box (target = dialog) menutup dialog.
        if (event.target === event.currentTarget && !pending) onClose();
      }}
    >
      <div className="modal-box max-w-xl">
        <h2 id="menu-form-title" className="font-display text-xl font-semibold">
          {menu ? `Edit ${menu.name}` : "Tambah Menu"}
        </h2>

        <form onSubmit={handleSubmit} className="mt-4 space-y-3">
          <div className="grid gap-3 sm:grid-cols-2">
            <label className="block">
              <span className="mb-1 block text-sm font-semibold">Nama menu</span>
              <input
                required
                maxLength={120}
                value={form.name}
                onChange={setField("name")}
                className="input w-full"
              />
            </label>

            <label className="block">
              <span className="mb-1 block text-sm font-semibold">Kode menu</span>
              <input
                required
                maxLength={30}
                value={form.code}
                onChange={setField("code")}
                readOnly={menu !== null} // kode terkunci saat edit: identitas menu, tak boleh berubah
                className={`input w-full font-mono ${
                  menu ? "cursor-default bg-base-200 text-base-content/60" : ""
                }`}
                placeholder="MN-K7P2QX"
              />
            </label>

            <label className="block">
              <span className="mb-1 block text-sm font-semibold">Kategori</span>
              <select
                required
                value={form.category_id}
                onChange={setField("category_id")}
                className="select w-full"
              >
                <option value="" disabled>
                  Pilih kategori
                </option>
                {categories.map((category) => (
                  <option key={category.id} value={category.id}>
                    {category.name}
                  </option>
                ))}
              </select>
            </label>

            <label className="block">
              <span className="mb-1 block text-sm font-semibold">
                Harga dasar (Rp)
              </span>
              <input
                required
                type="number"
                min={1000}
                step={500}
                inputMode="numeric"
                value={form.base_price}
                onChange={setField("base_price")}
                className="input w-full font-mono tabular-nums"
              />
            </label>
          </div>

          <label className="block">
            <span className="mb-1 block text-sm font-semibold">Deskripsi</span>
            <textarea
              rows={2}
              value={form.description}
              onChange={setField("description")}
              className="textarea w-full"
            />
          </label>

          <div>
            <label className="block">
              <span className="mb-1 block text-sm font-semibold">
                URL gambar
              </span>
              <input
                type="url"
                value={form.image_url}
                onChange={setField("image_url")}
                className="input w-full"
                placeholder="https://…"
              />
            </label>
            {showPreview ? (
              <img
                src={form.image_url}
                alt="Pratinjau gambar menu"
                className="mt-2 aspect-video w-full rounded-field border border-base-300 object-cover"
                onError={() => setBrokenImage(true)}
              />
            ) : (
              <p className="mt-2 flex items-center gap-1 text-xs text-base-content/50">
                <ImageIcon aria-hidden="true" size={14} />
                {form.image_url.trim() === ""
                  ? "Tanpa gambar — kartu menu memakai ikon placeholder."
                  : "URL gambar tidak dapat ditampilkan."}
              </p>
            )}
          </div>

          {/* BR-05: harga pesanan lama tidak boleh berubah. */}
          {menu && (
            <p className="alert alert-warning text-xs">
              <TriangleAlert aria-hidden="true" size={16} />
              Perubahan harga hanya berlaku untuk pesanan baru dan tidak
              mengubah pesanan yang sudah dibuat.
            </p>
          )}

          <div className="modal-action">
            <button
              type="button"
              className="btn btn-ghost"
              onClick={onClose}
              disabled={pending}
            >
              Batal
            </button>
            <button
              type="submit"
              className="btn btn-primary"
              disabled={pending}
              aria-busy={pending}
            >
              {pending ? "Menyimpan…" : "Simpan"}
            </button>
          </div>
        </form>
      </div>
    </dialog>
  );
};

export default MenuFormDialog;
