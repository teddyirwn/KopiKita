import OrderCard from "./OrderCard";

const OrderColumn = ({ title, badge, orders, emptyText = "Belum ada pesanan." }) => (
  <section
    aria-label={title}
    className="flex flex-col rounded-lg border border-base-300 bg-base-200/70"
  >
    <header className="flex items-center justify-between gap-2 border-b border-base-300 px-3 py-2">
      <h2 className="font-display text-sm font-bold tracking-wide uppercase">
        {title}
      </h2>
      <span className={`badge badge-sm font-semibold ${badge}`}>
        {orders.length}
      </span>
    </header>

    <div className="flex flex-1 flex-col gap-3 p-3">
      {orders.length === 0 ? (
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
