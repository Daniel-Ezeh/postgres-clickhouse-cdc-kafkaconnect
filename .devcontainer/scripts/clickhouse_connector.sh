#!/bin/bash
set -e

SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
REPO_ROOT="$(dirname "$SCRIPT_DIR")"
ENV_FILE="$REPO_ROOT/.env"



# Load env
set -o allexport
source "$ENV_FILE"
set +o allexport

# "$SCRIPT_DIR/ch_migrate.sh"

IFS=',' read -ra TABLE_ARRAY <<< "$TABLE_LIST"

for TABLE in "${TABLE_ARRAY[@]}"; do

    TOPIC="cdc.public.${TABLE}"
    CONNECTOR_NAME="clickhouse-sink-${TABLE}"

    echo "Resetting connector: $CONNECTOR_NAME"

    DELETE_RESPONSE_FILE=$(mktemp)
    DELETE_STATUS=$(curl -sS -o "$DELETE_RESPONSE_FILE" -w "%{http_code}" \
        -X DELETE "$KAFKA_CONNECT_URL/connectors/$CONNECTOR_NAME")
    if [[ -s "$DELETE_RESPONSE_FILE" ]]; then
        cat "$DELETE_RESPONSE_FILE"
        echo
    fi
    rm -f "$DELETE_RESPONSE_FILE"
    if [[ "$DELETE_STATUS" != "204" && "$DELETE_STATUS" != "404" ]]; then
        echo "Failed to delete $CONNECTOR_NAME (HTTP $DELETE_STATUS)"
        exit 1
    fi

    JSON_PAYLOAD=$(cat <<EOF
{
  "name": "$CONNECTOR_NAME",
  "config": {
    "connector.class": "com.clickhouse.kafka.connect.ClickHouseSinkConnector",
    "tasks.max": "1",
    "topics": "$TOPIC",
    "exactlyOnce": "true",
    "ssl": "false",
    "hostname": "$CLICKHOUSE_HOST",
    "port": "$CLICKHOUSE_PORT",
    "database": "$CLICKHOUSE_DB",
    "username": "$CLICKHOUSE_USER",
    "password": "$CLICKHOUSE_PASSWORD",
    "clickhouse.table": "$TABLE",
    "value.converter": "io.confluent.connect.avro.AvroConverter",
    "key.converter": "io.confluent.connect.avro.AvroConverter",
    "value.converter.schema.registry.url": "http://redpanda:8081",
    "key.converter.schema.registry.url": "http://redpanda:8081",
    "errors.tolerance": "all",
    "errors.log.enable": "true",
    "value.converter.schemas.enable": "true",
    "clickhouse.insert.batch.size": "1000",
    "topic2TableMap": "$TOPIC=$TABLE",
    "clickhouseSettings": "async_insert=0,wait_for_async_insert=0"
  }
}
EOF
)

    CREATE_RESPONSE_FILE=$(mktemp)
    CREATE_STATUS=$(curl -sS -o "$CREATE_RESPONSE_FILE" -w "%{http_code}" \
        -X POST "$KAFKA_CONNECT_URL/connectors" \
        -H "Content-Type: application/json" \
        --data-raw "$JSON_PAYLOAD")
    if [[ -s "$CREATE_RESPONSE_FILE" ]]; then
        cat "$CREATE_RESPONSE_FILE"
        echo
    fi
    rm -f "$CREATE_RESPONSE_FILE"
    if [[ "$CREATE_STATUS" != "201" ]]; then
        echo "Failed to create $CONNECTOR_NAME (HTTP $CREATE_STATUS)"
        exit 1
    fi

    echo "✔ $CONNECTOR_NAME recreated"
done
