#!/bin/bash
set -e

SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
REPO_ROOT="$(dirname "$SCRIPT_DIR")"
ENV_FILE="$REPO_ROOT/../.env.example"



# Load env
set -o allexport
source "$ENV_FILE"
set +o allexport

IFS=',' read -ra TABLE_ARRAY <<< "$TABLE_LIST"

for TABLE in "${TABLE_ARRAY[@]}"; do

    TOPIC="cdc.public.${TABLE}"
    CONNECTOR_NAME="clickhouse-sink-${TABLE}"

    echo "Deploying connector: $CONNECTOR_NAME"

    JSON_PAYLOAD=$(cat <<EOF
{
  "name": "$CONNECTOR_NAME",
  "config": {
    "connector.class": "com.clickhouse.kafka.connect.ClickHouseSinkConnector",
    "tasks.max": "1",
    "topics": "$TOPIC",
    "exactlyOnce": "false",
    "ssl": "false",
    "hostname": "$CLICKHOUSE_HOST",
    "port": "$CLICKHOUSE_PORT",
    "database": "$CLICKHOUSE_DB",
    "username": "$CLICKHOUSE_USER",
    "password": "$CLICKHOUSE_PASSWORD",
    "clickhouse.table": "$TABLE",
    "value.converter": "io.confluent.connect.avro.AvroConverter",
    "key.converter": "io.confluent.connect.avro.AvroConverter",
    "value.converter.schema.registry.url": "http://schema-registry:8081",
    "key.converter.schema.registry.url": "http://schema-registry:8081",
    "errors.tolerance": "all",
    "errors.log.enable": "true",
    "value.converter.schemas.enable": "true",
    "clickhouse.insert.batch.size": "1000",
    "topic2TableMap": "$TOPIC=$TABLE",
    "clickhouseSettings": "async_insert=1,wait_for_async_insert=1"
  }
}
EOF
)

    curl -s -X POST "$KAFKA_CONNECT_URL/connectors" \
        -H "Content-Type: application/json" \
        --data-raw "$JSON_PAYLOAD"

    echo "✔ $CONNECTOR_NAME deployed"
done
