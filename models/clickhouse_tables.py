from sqlalchemy import Column, func
from clickhouse_sqlalchemy import types, engines
from models.config import CHBase


class UserDetails(CHBase):
    __tablename__ = "user_details"

    user_id = Column(types.String,nullable=False,primary_key=True)
    first_name = Column(types.String,nullable=False)
    last_name = Column(types.String,nullable=True)
    gender = Column(types.String,nullable=True)

    __table_args__ = (
        engines.ReplacingMergeTree(
            order_by=("user_id")
        ),
    )
