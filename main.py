from models.basemodel import init_db
from models.postgres_tables import UserDetails
from models.config import dbSession
# init_db()

record = UserDetails(
    user_id='user_4',
    first_name='John',
    last_name='Doe',
    gender='Male'
)

session = dbSession()
session.add(record)
session.commit()
print("Record added successfully")
