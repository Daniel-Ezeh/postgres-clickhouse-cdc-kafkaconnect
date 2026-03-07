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

KAFKA_CONNECT_URL="${KAFKA_CONNECT_URL:-http://kafka-connect:8083}"
DEBEZIUM_CONNECT_URL="${DEBEZIUM_CONNECT_URL:-http://debezium:8083}"
REDPANDA_ADMIN_URL="${REDPANDA_ADMIN_URL:-http://redpanda:9644}"
REDPANDA_KAFKA_REST_URL="${REDPANDA_KAFKA_REST_URL:-http://redpanda:8082}"
TOPIC_PREFIX="${TOPIC_PREFIX:-cdc}"
SCHEMA_TOPIC="${SCHEMA_TOPIC:-schema-changes.${TOPIC_PREFIX}}"

run_ch_query() {
  local query="$1"
  local response_file
  response_file="$(mktemp)"
  local http_status
  http_status=$(curl -sS -o "$response_file" -w "%{http_code}" \
    -u "${CLICKHOUSE_USER}:${CLICKHOUSE_PASSWORD}" \
    "${CLICKHOUSE_URL}/?database=${CLICKHOUSE_DB}" \
    --data-binary "$query")

  if [[ "$http_status" -lt 200 || "$http_status" -ge 300 ]]; then
    echo "ClickHouse query failed (HTTP ${http_status}):"
    cat "$response_file"
    echo
    rm -f "$response_file"
    return 1
  fi

  cat "$response_file"
  rm -f "$response_file"
}

delete_connector_if_exists() {
  local base_url="$1"
  local connector_name="$2"
  local response_file
  response_file="$(mktemp)"

  local status
  status=$(curl -sS -o "$response_file" -w "%{http_code}" \
    -X DELETE "${base_url}/connectors/${connector_name}")

  if [[ -s "$response_file" ]]; then
    cat "$response_file"
    echo
  fi
  rm -f "$response_file"

  if [[ "$status" != "204" && "$status" != "404" ]]; then
    echo "Failed to delete connector '${connector_name}' on ${base_url} (HTTP ${status})"
    exit 1
  fi
}

stop_connector_if_exists() {
  local base_url="$1"
  local connector_name="$2"
  local response_file
  response_file="$(mktemp)"

  local status
  status=$(curl -sS -o "$response_file" -w "%{http_code}" \
    -X PUT "${base_url}/connectors/${connector_name}/stop")

  if [[ "$status" == "200" || "$status" == "202" || "$status" == "204" || "$status" == "404" ]]; then
    echo "Connector stop: ${connector_name} on ${base_url} (HTTP ${status})"
  else
    echo "Failed to stop connector '${connector_name}' on ${base_url} (HTTP ${status})"
    cat "$response_file"
    echo
    rm -f "$response_file"
    exit 1
  fi

  rm -f "$response_file"
}

reset_connector_offsets_if_exists() {
  local base_url="$1"
  local connector_name="$2"
  local response_file
  response_file="$(mktemp)"

  local status
  status=$(curl -sS -o "$response_file" -w "%{http_code}" \
    -X DELETE "${base_url}/connectors/${connector_name}/offsets")

  if [[ "$status" == "200" || "$status" == "202" || "$status" == "204" || "$status" == "404" ]]; then
    echo "Offset reset: ${connector_name} on ${base_url} (HTTP ${status})"
  else
    echo "Failed to reset offsets for '${connector_name}' on ${base_url} (HTTP ${status})"
    cat "$response_file"
    echo
    rm -f "$response_file"
    exit 1
  fi

  rm -f "$response_file"
}

get_redpanda_cluster_id() {
  local payload
  payload=$(curl -sS "${REDPANDA_KAFKA_REST_URL}/v3/clusters" || true)
  echo "$payload" | sed -n 's/.*"cluster_id":"\([^"]*\)".*/\1/p' | head -n1
}


echo "Starting ClickHouse resync flow..."

IFS=',' read -ra TABLE_ARRAY <<< "${TABLE_LIST}"

echo "1/5 Deleting ClickHouse sink connectors..."
for TABLE in "${TABLE_ARRAY[@]}"; do
  TABLE="$(echo "$TABLE" | xargs)"
  [[ -z "$TABLE" ]] && continue
  stop_connector_if_exists "$KAFKA_CONNECT_URL" "clickhouse-sink-${TABLE}"
  reset_connector_offsets_if_exists "$KAFKA_CONNECT_URL" "clickhouse-sink-${TABLE}"
  delete_connector_if_exists "$KAFKA_CONNECT_URL" "clickhouse-sink-${TABLE}"
done

echo "2/5 Deleting Debezium source connector..."
stop_connector_if_exists "$DEBEZIUM_CONNECT_URL" "postgres-source"
reset_connector_offsets_if_exists "$DEBEZIUM_CONNECT_URL" "postgres-source"
delete_connector_if_exists "$DEBEZIUM_CONNECT_URL" "postgres-source"


echo "3/5 Dropping ClickHouse tables..."
for TABLE in "${TABLE_ARRAY[@]}"; do
  TABLE="$(echo "$TABLE" | xargs)"
  [[ -z "$TABLE" ]] && continue

  run_ch_query "DROP TABLE IF EXISTS \`${CLICKHOUSE_DB}\`.\`${TABLE}\`"
  echo "Dropped ClickHouse table: ${TABLE}"
done

echo "4/5 Recreating tables from SQLAlchemy models..."
if command -v poetry >/dev/null 2>&1; then
  poetry run python -c "from models.basemodel import init_ch_db; init_ch_db()"
else
  python -c "from models.basemodel import init_ch_db; init_ch_db()"
fi
bash "$SCRIPT_DIR/ch_migrate.sh"

echo "5/5 Recreating source + sink connectors..."
bash "$SCRIPT_DIR/debezuim_connector.sh"
bash "$SCRIPT_DIR/clickhouse_connector.sh"

echo "Resync complete. Debezium will republish snapshot and sink will refill ClickHouse."
