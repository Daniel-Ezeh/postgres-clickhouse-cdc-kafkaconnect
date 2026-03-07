from models.basemodel import init_ch_db, init_pg_db
from models.postgres_tables import UserDetails
from models.config import dbSession
init_pg_db()
init_ch_db()

record = UserDetails(
    user_id='user_3',
    first_name='John',
    last_name='Doe',
    gender='Male'
)

session = dbSession()
session.add(record)
session.commit()
print("Record added successfully")
