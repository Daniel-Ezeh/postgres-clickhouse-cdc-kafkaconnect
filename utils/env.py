import os
from pathlib import Path

from dotenv import load_dotenv

BASE_DIR = Path(__file__).resolve().parent
PROJECT_ROOT = BASE_DIR.parent

# Load env values from common project locations.
# Priority order:
# 1) Existing OS environment
# 2) .env in project root
# 3) .devcontainer/.env
ENV_CANDIDATES = [
    PROJECT_ROOT / ".env",
    PROJECT_ROOT / ".devcontainer" / ".env",
]

for env_file in ENV_CANDIDATES:
    if env_file.exists():
        load_dotenv(env_file, override=False)

# Databases
POSTGRES_DB_URL = os.getenv("POSTGRES_DB_URL")
CH_DB_URL = os.getenv("CH_DB_URL")
KAFKA_CONNECT_URL = os.getenv("KAFKA_CONNECT_URL", "http://kafka-connect:8083")

CLICKHOUSE_DB = os.getenv("CLICKHOUSE_DB", "default")
CLICKHOUSE_TABLE = os.getenv("CLICKHOUSE_TABLE", "meter_metadata")
CLICKHOUSE_USER = os.getenv("CLICKHOUSE_USER", "default")
CLICKHOUSE_PASSWORD = os.getenv("CLICKHOUSE_PASSWORD", "password123")
CLICKHOUSE_URL = os.getenv("CLICKHOUSE_URL", "http://clickhouse-db:8123")
