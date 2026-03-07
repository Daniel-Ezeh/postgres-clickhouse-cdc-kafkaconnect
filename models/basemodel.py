from sqlalchemy import text

from models.config import (db_engine, dbSession, db, ch_engine, CHBase)

class BaseModel(db.Model):
    __abstract__ = True

    def insert(self, session=None):
        session = session or dbSession()
        try:
            session.add(self)
            session.commit()
        except Exception as e:
            print(f"Error inserting into the database: {e}")
            session.rollback()
            raise

    def update(self, session=None):
        session = session or dbSession()
        session.commit()

    def delete(self, session=None):
        session = session or dbSession()
        session.delete(self)
        session.commit()

    @staticmethod
    def insert_all(batch=None, session=None):
        """
        Performs the bulk insert operation using the provided session.
        """
        session = session or dbSession()
        try:
            session.add_all(batch)
            session.commit()
            
        except Exception as e:
            session.rollback()
            raise Exception(f"Error inserting into the database: {e}")
   



# ---------------------------------------------
# Function to create all tables automatically
# ---------------------------------------------
def init_pg_db():
    """
    Initialize the database and create all tables if they don't exist.
    """
    from models.postgres_tables import UserDetails

    # Creating all tables
    db.Model.metadata.create_all(bind=db_engine, checkfirst=True)
    with db_engine.begin() as conn:
        conn.execute(text("ALTER TABLE IF EXISTS public.user_details REPLICA IDENTITY FULL"))
        conn.execute(text("ALTER TABLE IF EXISTS public.user_account REPLICA IDENTITY FULL"))
    print("All Postgres tables recreated")



def init_ch_db():
    """
    Initialize the ClickHouse database and create all tables if they don't exist.
    """
    from models.clickhouse_tables import UserDetails

    CHBase.metadata.drop_all(ch_engine)
    CHBase.metadata.create_all(ch_engine, checkfirst=True)
    print("All ClickHouse tables initialized")