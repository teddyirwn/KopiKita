import { useCallback, useEffect, useRef, useState } from "react";
import { Image as ImageIcon, TriangleAlert } from "lucide-react";

const initialForm = (menu, defaultCode) =>
  menu
    ? {
        code: menu.code ?? "",
        name: menu.name ?? "",
        category_id: String(menu.category?.id ?? ""),
        base_price: String(menu.base_price ?? ""),
        description: menu.description ?? "",
      }
    : {
        code: defaultCode,
        name: "",
        category_id: "",
        base_price: "",
        description: "",
      };

const ACCEPTED_TYPES = ["image/jpeg", "image/jpg", "image/png", "image/webp"];
const MAX_FILE_SIZE = 2 * 1024 * 1024; // 2 MB, sama dengan validasi backend.

const formatFileSize = (bytes) =>
  bytes >= 1024 * 1024
    ? `${(bytes / (1024 * 1024)).toFixed(1)} MB`
    : `${Math.round(bytes / 1024)} KB`;

// FR-W05 / BR-05: form tambah & edit master menu (khusus admin).
// Gambar menu diunggah sebagai file (multipart) alih-alih URL.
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
  const [file, setFile] = useState(null);
  const [fileError, setFileError] = useState("");
  // Saat edit tanpa file baru: pratinjau memakai gambar lama dari server.
  const [previewUrl, setPreviewUrl] = useState(() => menu?.image_url ?? "");
  const [brokenImage, setBrokenImage] = useState(false);
  const lastObjectUrl = useRef(null);

  useEffect(
    () => () => {
      // Lepaskan object URL saat dialog ditutup.
      if (lastObjectUrl.current) URL.revokeObjectURL(lastObjectUrl.current);
    },
    [],
  );

  const setField = (key) => (event) => {
    const { value } = event.target;
    setForm((prev) => ({ ...prev, [key]: value }));
  };

  const handleFileChange = (event) => {
    const selected = event.target.files?.[0] ?? null;
    setBrokenImage(false);

    if (!selected) {
      setFile(null);
      setFileError("");
      setPreviewUrl(menu?.image_url ?? "");
      return;
    }

    if (!ACCEPTED_TYPES.includes(selected.type)) {
      setFile(null);
      setFileError("Format gambar harus JPG, JPEG, PNG, atau WebP.");
      return;
    }

    if (selected.size > MAX_FILE_SIZE) {
      setFile(null);
      setFileError("Ukuran gambar maksimal 2 MB.");
      return;
    }

    if (lastObjectUrl.current) URL.revokeObjectURL(lastObjectUrl.current);

    const objectUrl = URL.createObjectURL(selected);
    lastObjectUrl.current = objectUrl;
    setFile(selected);
    setFileError("");
    setPreviewUrl(objectUrl);
  };

  const handleSubmit = (event) => {
    event.preventDefault();

    const data = new FormData();
    data.set("code", form.code.trim());
    data.set("name", form.name.trim());
    data.set("category_id", String(Number(form.category_id)));
    data.set("base_price", String(Number(form.base_price)));
    data.set("description", form.description.trim());
    if (file) data.set("image", file);

    onSubmit(data);
  };

  // Elemen <dialog> baru dibuat saat mount -> tampilkan sebagai modal di top layer.
  const dialogRef = useCallback((node) => {
    if (node && !node.open) node.showModal();
  }, []);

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
                placeholder="contoh: Kopi Susu Gula Aren"
                className="input w-full"
              />
            </label>

            <label className="block">
              <span className="mb-1 block text-sm font-semibold">Kode menu</span>
              <input
                value={form.code}
                readOnly // kode dibuat sistem (MN-XXXXXX acak): identitas menu, tak boleh diedit
                className="input w-full cursor-default bg-base-200 font-mono text-base-content/60"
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
                placeholder="15000"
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
              placeholder="contoh: espresso, susu, gula aren"
              className="textarea w-full"
            />
          </label>

          <div>
            <span className="mb-1 block text-sm font-semibold">
              Gambar menu
            </span>
            <input
              type="file"
              accept="image/jpeg,image/png,image/webp"
              onChange={handleFileChange}
              className="file-input w-full"
            />
            {file && (
              <p className="mt-1 text-xs text-base-content/60">
                {file.name} — {formatFileSize(file.size)}
              </p>
            )}
            {fileError ? (
              <p className="mt-1 text-xs text-error" role="alert">
                {fileError}
              </p>
            ) : previewUrl && !brokenImage ? (
              <img
                src={previewUrl}
                alt="Pratinjau gambar menu"
                className="mt-2 aspect-video w-full rounded-field border border-base-300 object-cover"
                onError={() => setBrokenImage(true)}
              />
            ) : (
              <p className="mt-2 flex items-center gap-1 text-xs text-base-content/50">
                <ImageIcon aria-hidden="true" size={14} />
                {previewUrl
                  ? "Gambar lama tidak dapat ditampilkan."
                  : "Tanpa gambar — kartu menu memakai ikon placeholder."}
              </p>
            )}
            {menu && (
              <p className="mt-1 text-xs text-base-content/50">
                Biarkan kosong untuk mempertahankan gambar lama.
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
