import os
from dotenv import load_dotenv

try:
    BASE_DIR = os.path.dirname(os.path.abspath(__file__))
except NameError:
    BASE_DIR = os.getcwd()

# Going up one directory
PARENT_DIR = os.path.dirname(BASE_DIR)
ENV_PATH = os.path.join(PARENT_DIR, ".env.example")
# Load the env file
load_dotenv(ENV_PATH)

# Databases
POSTGRES_DB_URL = os.environ.get("POSTGRES_DB_URL")
CH_DB_URL = os.environ.get("CH_DB_URL")
KAFKA_CONNECT_URL = os.getenv("KAFKA_CONNECT_URL", "http://kafka-connect:8083")

CLICKHOUSE_DB = os.getenv("CLICKHOUSE_DB", "default")
CLICKHOUSE_TABLE = os.getenv("CLICKHOUSE_TABLE", "meter_metadata")
CLICKHOUSE_USER = os.getenv("CLICKHOUSE_USER", "default")
CLICKHOUSE_PASSWORD = os.getenv("CLICKHOUSE_PASSWORD", "password123")
CLICKHOUSE_URL = os.getenv("CLICKHOUSE_URL", "http://clickhouse-db:8123")
