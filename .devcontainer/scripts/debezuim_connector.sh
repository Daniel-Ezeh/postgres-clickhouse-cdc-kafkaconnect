#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
REPO_ROOT="$(dirname "$SCRIPT_DIR")"
ENV_FILE="$REPO_ROOT/.env"

if [[ -f "$ENV_FILE" ]]; then
  set -o allexport
  source "$ENV_FILE"
  set +o allexport
fi

POSTGRES_DB="${POSTGRES_DB:-codespace}"
POSTGRES_USER="${POSTGRES_USER:-postgres}"
POSTGRES_PASSWORD="${POSTGRES_PASSWORD:-postgres}"
POSTGRES_HOST="${POSTGRES_HOST:-postgres}"
POSTGRES_PORT="${POSTGRES_PORT:-5432}"

if command -v psql >/dev/null 2>&1; then
  PGPASSWORD="$POSTGRES_PASSWORD" psql \
    -h "$POSTGRES_HOST" \
    -p "$POSTGRES_PORT" \
    -U "$POSTGRES_USER" \
    -d "$POSTGRES_DB" \
    -c "ALTER TABLE IF EXISTS public.user_details REPLICA IDENTITY FULL;" \
    -c "ALTER TABLE IF EXISTS public.user_account REPLICA IDENTITY FULL;"
else
  echo "psql not found; skipping REPLICA IDENTITY setup in this script."
fi

curl -X DELETE http://debezium:8083/connectors/postgres-source

curl --location --request POST 'http://debezium:8083/connectors' \
  --header 'Content-Type: application/json' \
  --data-raw "{
    \"name\": \"postgres-source\",
    \"config\": {
      \"connector.class\": \"io.debezium.connector.postgresql.PostgresConnector\",
      \"database.dbname\": \"${POSTGRES_DB}\",
      \"database.history.kafka.bootstrap.servers\": \"redpanda:9092\",
      \"database.history.kafka.topic\": \"schema-changes.cdc\",
      \"database.hostname\": \"${POSTGRES_HOST}\",
      \"database.password\": \"${POSTGRES_PASSWORD}\",
      \"database.port\": \"${POSTGRES_PORT}\",
      \"database.server.name\": \"postgres\",
      \"database.user\": \"${POSTGRES_USER}\",
      \"name\": \"postgres-source\",
      \"plugin.name\": \"pgoutput\",
      \"table.include.list\": \"public.user_details, public.user_account\",
      \"tasks.max\": \"1\",
      \"topic.creation.default.cleanup.policy\": \"delete\",
      \"topic.creation.default.partitions\": \"1\",
      \"topic.creation.default.replication.factor\": \"1\",
      \"topic.creation.default.retention.ms\": \"604800000\",
      \"topic.creation.enable\": \"true\",
      \"topic.prefix\": \"cdc\",
      \"database.history.skip.unparseable.ddl\": \"true\",
      \"value.converter\": \"io.confluent.connect.avro.AvroConverter\",
      \"key.converter\": \"io.confluent.connect.avro.AvroConverter\",
      \"value.converter.schema.registry.url\": \"http://redpanda:8081\",
      \"key.converter.schema.registry.url\": \"http://redpanda:8081\",
      \"transforms\": \"unwrap\",
      \"transforms.unwrap.type\": \"io.debezium.transforms.ExtractNewRecordState\",
      \"transforms.unwrap.delete.handling.mode\": \"rewrite\",
      \"transforms.unwrap.drop.tombstones\": \"true\",
      \"snapshot.mode\": \"initial\"
    }
  }"

