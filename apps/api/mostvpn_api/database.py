"""SQLAlchemy models and database session construction for MOSTVPN persistence."""

from datetime import datetime, timezone

from sqlalchemy import (
    Boolean,
    DateTime,
    ForeignKey,
    Integer,
    String,
    Text,
    UniqueConstraint,
    create_engine,
    event,
)
from sqlalchemy.orm import DeclarativeBase, Mapped, mapped_column, relationship, sessionmaker


def utcnow() -> datetime:
    """Return the current timezone-aware UTC timestamp."""
    return datetime.now(timezone.utc)


class Base(DeclarativeBase):
    """Base class for all MOSTVPN SQLAlchemy models."""


class User(Base):
    """Persist a VPN account and its authentication metadata."""

    __tablename__ = "users"
    id: Mapped[int] = mapped_column(primary_key=True)
    email: Mapped[str] = mapped_column(String(320), unique=True, index=True)
    password_hash: Mapped[str] = mapped_column(String(256))
    is_admin: Mapped[bool] = mapped_column(Boolean, default=False)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow)


class Membership(Base):
    """Store the current entitlement and registered-device allowance."""

    __tablename__ = "memberships"
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), primary_key=True)
    expires_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))
    max_devices: Mapped[int] = mapped_column(Integer, default=2)
    enabled: Mapped[bool] = mapped_column(Boolean, default=True)


class Device(Base):
    """Record a client-reported device fingerprint for account-level limits."""

    __tablename__ = "devices"
    __table_args__ = (UniqueConstraint("user_id", "fingerprint", name="uq_user_device"),)
    id: Mapped[int] = mapped_column(primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    fingerprint: Mapped[str] = mapped_column(String(128))
    label: Mapped[str] = mapped_column(String(80))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow)


class Node(Base):
    """Describe a VPN node; health is currently supplied by an operator."""

    __tablename__ = "nodes"
    id: Mapped[int] = mapped_column(primary_key=True)
    name: Mapped[str] = mapped_column(String(80))
    country: Mapped[str] = mapped_column(String(2))
    city: Mapped[str] = mapped_column(String(80))
    protocol: Mapped[str] = mapped_column(String(32))
    priority: Mapped[int] = mapped_column(Integer, default=100)
    enabled: Mapped[bool] = mapped_column(Boolean, default=True)
    healthy: Mapped[bool] = mapped_column(Boolean, default=False)
    last_checked_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    # Each credential must be provisioned on the actual node by an operator first.
    credentials: Mapped[list["Credential"]] = relationship(back_populates="node")


class Credential(Base):
    """Store an encrypted, user-specific VPN URI assigned to a node."""

    __tablename__ = "credentials"
    __table_args__ = (UniqueConstraint("node_id", "user_id", name="uq_node_user"),)
    id: Mapped[int] = mapped_column(primary_key=True)
    node_id: Mapped[int] = mapped_column(ForeignKey("nodes.id", ondelete="CASCADE"), index=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    encrypted_uri: Mapped[str] = mapped_column(Text)
    enabled: Mapped[bool] = mapped_column(Boolean, default=True)
    node: Mapped[Node] = relationship(back_populates="credentials")


class SubscriptionToken(Base):
    """Persist only a digest of each revocable subscription URL token."""

    __tablename__ = "subscription_tokens"
    id: Mapped[int] = mapped_column(primary_key=True)
    user_id: Mapped[int] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    token_hash: Mapped[str] = mapped_column(String(64), unique=True, index=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow)
    revoked: Mapped[bool] = mapped_column(Boolean, default=False)


def make_session(database_url: str):
    """Create the SQLAlchemy engine and non-expiring session factory.

    SQLite does not enforce foreign-key constraints unless each DB-API
    connection explicitly enables them. The connection hook is intentionally
    scoped to SQLite so PostgreSQL behavior and existing deployments remain
    unchanged.

    Args:
        database_url: SQLAlchemy connection URL.

    Returns:
        A tuple containing the engine and its session factory.
    """
    is_sqlite = database_url.startswith("sqlite:")
    options = {"connect_args": {"check_same_thread": False}} if is_sqlite else {}
    engine = create_engine(database_url, pool_pre_ping=True, **options)

    if is_sqlite:
        @event.listens_for(engine, "connect")
        def enable_sqlite_foreign_keys(dbapi_connection, _connection_record):
            """Enable SQLite foreign-key enforcement for each new connection."""
            cursor = dbapi_connection.cursor()
            try:
                cursor.execute("PRAGMA foreign_keys=ON")
            finally:
                cursor.close()

    return engine, sessionmaker(engine, expire_on_commit=False)
