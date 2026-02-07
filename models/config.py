from flask_sqlalchemy import SQLAlchemy
from clickhouse_sqlalchemy import get_declarative_base

from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker
from utils.env import (POSTGRES_DB_URL, CH_DB_URL)


db = SQLAlchemy()
db_engine = create_engine(POSTGRES_DB_URL)
dbSession = sessionmaker(bind=db_engine)

ch_engine = create_engine(CH_DB_URL)
CHBase = get_declarative_base()
