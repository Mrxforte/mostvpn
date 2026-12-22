"""Regression tests for database connection safety and referential integrity."""

from sqlalchemy import delete, func, select

from mostvpn_api.database import Base, Membership, User, make_session, utcnow


def test_sqlite_enables_foreign_keys_and_cascades_user_data(tmp_path):
    """SQLite must enforce declared foreign keys on every pooled connection."""
    database_url = f"sqlite:///{tmp_path / 'integrity.db'}"
    engine, sessions = make_session(database_url)
    Base.metadata.create_all(engine)

    with sessions() as session:
        user = User(email="cascade@example.com", password_hash="not-a-real-hash")
        session.add(user)
        session.flush()
        session.add(Membership(user_id=user.id, expires_at=utcnow(), max_devices=1))
        session.commit()
        user_id = user.id

    with engine.connect() as connection:
        pragma_value = connection.exec_driver_sql("PRAGMA foreign_keys").scalar_one()
    assert pragma_value == 1

    with sessions.begin() as session:
        session.execute(delete(User).where(User.id == user_id))

    with sessions() as session:
        remaining = session.scalar(
            select(func.count()).select_from(Membership).where(Membership.user_id == user_id)
        )
    assert remaining == 0
    engine.dispose()
