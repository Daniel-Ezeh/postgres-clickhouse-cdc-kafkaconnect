from sqlalchemy import Column
from clickhouse_sqlalchemy import types, engines
from models.config import CHBase


class UserDetails(CHBase):
    __tablename__ = "user_details"

    user_id = Column(types.String, nullable=False, primary_key=True)
    first_name = Column(types.Nullable(types.String), nullable=True)
    last_name = Column(types.Nullable(types.String), nullable=True)
    gender = Column(types.Nullable(types.String), nullable=True)
    deleted_flag = Column("__deleted", types.Nullable(types.String), nullable=True)

    __table_args__ = (
        engines.ReplacingMergeTree(
            order_by=("user_id")
        ),
    )
