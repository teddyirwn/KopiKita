const Pagination = ({ pagination, onPage }) => {
  if (!pagination || pagination.last_page <= 1) return null;

  return (
    <nav
      aria-label="Paginasi"
      className="flex flex-wrap items-center justify-between gap-2 text-sm"
    >
      <p className="text-base-content/60">
        Halaman{" "}
        <span className="font-mono tabular-nums">{pagination.current_page}</span>{" "}
        dari <span className="font-mono tabular-nums">{pagination.last_page}</span>{" "}
        · <span className="font-mono tabular-nums">{pagination.total}</span> data
      </p>
      <div className="join">
        <button
          type="button"
          className="btn join-item btn-sm"
          disabled={pagination.current_page <= 1}
          onClick={() => onPage(pagination.current_page - 1)}
        >
          Sebelumnya
        </button>
        <button
          type="button"
          className="btn join-item btn-sm"
          disabled={pagination.current_page >= pagination.last_page}
          onClick={() => onPage(pagination.current_page + 1)}
        >
          Berikutnya
        </button>
      </div>
    </nav>
  );
};

export default Pagination;
