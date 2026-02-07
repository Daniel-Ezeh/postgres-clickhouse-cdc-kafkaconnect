from models.config import db
from sqlalchemy import  String

class UserDetails(db.Model):
    __tablename__ = "user_details"

    user_id = db.Column(String, primary_key=True)
    first_name = db.Column(String, nullable=False)
    last_name = db.Column(String, nullable=True)
    gender = db.Column(String, nullable=True)


    def __init__(self, user_id, first_name, last_name, gender):
        self.user_id = user_id
        self.first_name = first_name
        self.last_name = last_name
        self.gender = gender

    def format(self):
        return {
            "user_id": self.user_id,
            "first_name": self.first_name,
            "last_name": self.last_name,
            "gender": self.gender
            }
