const initials = (name = "") =>
  name
    .trim()
    .split(/\s+/)
    .slice(0, 2)
    .map((word) => word[0])
    .join("")
    .toUpperCase() || "?";

// FE-08: foto profil dengan fallback avatar inisial (FR-W10).
const UserAvatar = ({ user, size = "md", alt = "" }) => {
  const shape =
    size === "sm" ? "size-8 text-xs" : "size-20 text-2xl";

  if (user?.profile_photo_url) {
    return (
      <img
        src={user.profile_photo_url}
        alt={alt}
        className={`${shape} shrink-0 rounded-full object-cover`}
      />
    );
  }

  return (
    <span
      aria-hidden="true"
      className={`${shape} grid shrink-0 place-items-center rounded-full bg-primary font-display font-semibold text-primary-content`}
    >
      {initials(user?.name)}
    </span>
  );
};

export default UserAvatar;
