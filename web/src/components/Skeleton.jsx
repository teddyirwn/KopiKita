// Placeholder dekoratif; status loading dibacakan lewat teks sr-only di halaman.
const Skeleton = ({ className = "" }) => (
  <div aria-hidden="true" className={`skeleton ${className}`} />
);

// Baris skeleton untuk <tbody>; bentuk kolom mengikuti header tabel asli.
export const TableSkeleton = ({ columns, rows = 5 }) => (
  <>
    {Array.from({ length: rows }, (_, row) => (
      <tr key={row} aria-hidden="true">
        {Array.from({ length: columns }, (_, column) => (
          <td key={column}>
            <Skeleton className={`h-4 ${column === 0 ? "w-10" : "w-3/4"}`} />
          </td>
        ))}
      </tr>
    ))}
  </>
);

export default Skeleton;
