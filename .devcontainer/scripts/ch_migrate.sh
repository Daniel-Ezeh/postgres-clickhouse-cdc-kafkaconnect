#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
REPO_ROOT="$(dirname "$SCRIPT_DIR")"
ENV_FILE="$REPO_ROOT/.env"

# Load env
set -o allexport
source "$ENV_FILE"
set +o allexport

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

  rm -f "$response_file"
}

table_exists() {
  local table="$1"
  local exists
  exists=$(curl -sS \
    -u "${CLICKHOUSE_USER}:${CLICKHOUSE_PASSWORD}" \
    "${CLICKHOUSE_URL}/?database=${CLICKHOUSE_DB}" \
    --data-binary "EXISTS TABLE \`${CLICKHOUSE_DB}\`.\`${table}\`")
  [[ "$exists" == "1" ]]
}

echo "Waiting for ClickHouse at ${CLICKHOUSE_URL}..."
for i in {1..30}; do
  if run_ch_query "SELECT 1"; then
    echo "ClickHouse is ready"
    break
  fi
  if [[ "$i" -eq 30 ]]; then
    echo "ClickHouse is not reachable after retries"
    exit 1
  fi
  sleep 2
done

IFS=',' read -ra TABLE_ARRAY <<< "${TABLE_LIST}"
for TABLE in "${TABLE_ARRAY[@]}"; do
  TABLE="$(echo "$TABLE" | xargs)"
  [[ -z "$TABLE" ]] && continue

  echo "Applying migrations for table: ${TABLE}"
  if table_exists "$TABLE"; then
    run_ch_query "ALTER TABLE \`${CLICKHOUSE_DB}\`.\`${TABLE}\` ADD COLUMN IF NOT EXISTS \`__deleted\` Nullable(String)"
    # run_ch_query "ALTER TABLE \`${CLICKHOUSE_DB}\`.\`${TABLE}\` MODIFY COLUMN IF EXISTS \`first_name\` Nullable(String)"
    # run_ch_query "ALTER TABLE \`${CLICKHOUSE_DB}\`.\`${TABLE}\` MODIFY COLUMN IF EXISTS \`last_name\` Nullable(String)"
    # run_ch_query "ALTER TABLE \`${CLICKHOUSE_DB}\`.\`${TABLE}\` MODIFY COLUMN IF EXISTS \`gender\` Nullable(String)"
  else
    echo "Skipping ${TABLE}: table does not exist in ClickHouse"
  fi
done

echo "ClickHouse migrations completed"
