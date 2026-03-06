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

delete_topic_via_rest_proxy() {
  local topic="$1"
  local cluster_id
  cluster_id="$(get_redpanda_cluster_id)"
  if [[ -z "$cluster_id" ]]; then
    return 1
  fi

  local response_file
  response_file="$(mktemp)"
  local status
  status=$(curl -sS -o "$response_file" -w "%{http_code}" \
    -X DELETE "${REDPANDA_KAFKA_REST_URL}/v3/clusters/${cluster_id}/topics/${topic}")

  rm -f "$response_file"
  [[ "$status" == "200" || "$status" == "202" || "$status" == "204" || "$status" == "404" ]]
}

delete_topic_if_exists() {
  local topic="$1"
  local response_file
  response_file="$(mktemp)"

  local status
  status=$(curl -sS -o "$response_file" -w "%{http_code}" \
    -X DELETE "${REDPANDA_ADMIN_URL}/v1/kafka/topics/${topic}")

  if [[ "$status" == "200" || "$status" == "202" || "$status" == "204" ]]; then
    echo "Topic cleanup: ${topic} (HTTP ${status})"
  elif [[ "$status" == "404" ]]; then
    if delete_topic_via_rest_proxy "$topic"; then
      echo "Topic cleanup: ${topic} (admin API returned 404, deleted via Kafka REST API)"
    else
      echo "Topic cleanup: ${topic} (HTTP 404; not found or endpoint unavailable)"
    fi
  else
    echo "Failed to delete topic '${topic}' (HTTP ${status})"
    cat "$response_file"
    echo
    rm -f "$response_file"
    exit 1
  fi

  rm -f "$response_file"
}

echo "Starting ClickHouse resync flow..."

IFS=',' read -ra TABLE_ARRAY <<< "${TABLE_LIST}"

echo "1/6 Deleting ClickHouse sink connectors..."
for TABLE in "${TABLE_ARRAY[@]}"; do
  TABLE="$(echo "$TABLE" | xargs)"
  [[ -z "$TABLE" ]] && continue
  stop_connector_if_exists "$KAFKA_CONNECT_URL" "clickhouse-sink-${TABLE}"
  reset_connector_offsets_if_exists "$KAFKA_CONNECT_URL" "clickhouse-sink-${TABLE}"
  delete_connector_if_exists "$KAFKA_CONNECT_URL" "clickhouse-sink-${TABLE}"
done

echo "2/6 Deleting Debezium source connector..."
stop_connector_if_exists "$DEBEZIUM_CONNECT_URL" "postgres-source"
reset_connector_offsets_if_exists "$DEBEZIUM_CONNECT_URL" "postgres-source"
delete_connector_if_exists "$DEBEZIUM_CONNECT_URL" "postgres-source"

echo "3/6 Deleting CDC topics to force clean re-snapshot..."
for TABLE in "${TABLE_ARRAY[@]}"; do
  TABLE="$(echo "$TABLE" | xargs)"
  [[ -z "$TABLE" ]] && continue
  delete_topic_if_exists "${TOPIC_PREFIX}.public.${TABLE}"
done
delete_topic_if_exists "${SCHEMA_TOPIC}"

echo "4/6 Dropping and recreating ClickHouse tables..."
for TABLE in "${TABLE_ARRAY[@]}"; do
  TABLE="$(echo "$TABLE" | xargs)"
  [[ -z "$TABLE" ]] && continue

  if [[ "$(run_ch_query "EXISTS TABLE \`${CLICKHOUSE_DB}\`.\`${TABLE}\`")" != "1" ]]; then
    echo "Skipping ${TABLE}: table does not exist in ClickHouse"
    continue
  fi

  CREATE_SQL="$(run_ch_query "SHOW CREATE TABLE \`${CLICKHOUSE_DB}\`.\`${TABLE}\` FORMAT TSVRaw")"
  run_ch_query "DROP TABLE IF EXISTS \`${CLICKHOUSE_DB}\`.\`${TABLE}\`"
  run_ch_query "$CREATE_SQL"
  echo "Recreated ClickHouse table: ${TABLE}"
done

echo "5/6 Applying ClickHouse migration fixes..."
bash "$SCRIPT_DIR/ch_migrate.sh"

echo "6/6 Recreating source + sink connectors..."
bash "$SCRIPT_DIR/debezuim_connector.sh"
bash "$SCRIPT_DIR/clickhouse_connector.sh"

echo "Resync complete. Debezium will republish snapshot and sink will refill ClickHouse."
