import OrderCard from "./OrderCard";
import Skeleton from "../Skeleton";

const SkeletonCard = () => (
  <div
    aria-hidden="true"
    className="rounded-md border border-base-300 bg-base-100 p-3 shadow-[var(--kk-shadow-card)]"
  >
    <div className="flex items-start justify-between gap-2">
      <Skeleton className="h-7 w-32" />
      <Skeleton className="h-5 w-16 rounded-full" />
    </div>
    <Skeleton className="mt-2 h-3 w-24" />
    <div className="mt-3 border-t border-base-300 pt-2">
      <Skeleton className="h-4 w-2/3" />
    </div>
    <div className="mt-2 border-t border-base-300 pt-2">
      <Skeleton className="h-4 w-1/3" />
    </div>
  </div>
);

const OrderColumn = ({
  title,
  badge,
  orders,
  loading = false,
  emptyText = "Belum ada pesanan.",
}) => (
  <section
    aria-label={title}
    aria-busy={loading}
    className="flex flex-col rounded-lg border border-base-300 bg-base-200/70"
  >
    <header className="flex items-center justify-between gap-2 border-b border-base-300 px-3 py-2">
      <h2 className="font-display text-sm font-bold tracking-wide uppercase">
        {title}
      </h2>
      {loading ? (
        <Skeleton className="h-5 w-8 rounded-full" />
      ) : (
        <span className={`badge badge-sm font-semibold ${badge}`}>
          {orders.length}
        </span>
      )}
    </header>

    <div className="flex flex-1 flex-col gap-3 p-3">
      {loading ? (
        <>
          <SkeletonCard />
          <SkeletonCard />
        </>
      ) : orders.length === 0 ? (
        <p className="py-6 text-center text-xs text-base-content/50">
          {emptyText}
        </p>
      ) : (
        orders.map((order) => <OrderCard key={order.id} order={order} />)
      )}
    </div>
  </section>
);

export default OrderColumn;
