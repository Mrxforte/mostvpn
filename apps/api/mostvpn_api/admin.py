"""Create an initial operator account; only invoke in a private deployment."""
import os
from sqlalchemy import select
from .app import from_environment
from .database import Base, User, make_session
from .security import hash_password


def main():
    config = from_environment()
    email = os.environ['ADMIN_EMAIL'].strip().lower()
    password = os.environ['ADMIN_PASSWORD']
    if len(password) < 16:
        raise SystemExit('ADMIN_PASSWORD must have at least 16 characters')
    engine, sessions = make_session(config.database_url)
    Base.metadata.create_all(engine)
    with sessions() as session:
        if session.scalar(select(User).where(User.email == email)):
            raise SystemExit('Account already exists; refusing to alter its role')
        session.add(User(email=email, password_hash=hash_password(password), is_admin=True))
        session.commit()
    print('Admin created')


if __name__ == '__main__':
    main()
