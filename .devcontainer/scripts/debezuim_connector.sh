#!/usr/bin/env bash

curl -X DELETE http://debezium:8083/connectors/postgres-source


    curl --location --request POST 'http://debezium:8083/connectors' \
    --header 'Content-Type: application/json' \
    --data-raw '{
        "name": "postgres-source",
        "config": {
            "connector.class": "io.debezium.connector.postgresql.PostgresConnector",
            "database.dbname": "codespace",
            "database.history.kafka.bootstrap.servers": "kafka:9092",
            "database.history.kafka.topic": "schema-changes.cdc",
            "database.hostname": "postgres",
            "database.password": "postgres",
            "database.port": "5432",
            "database.server.name": "postgres",
            "database.user": "postgres",
            "name": "postgres-source",
            "plugin.name": "pgoutput",
            "table.include.list": "public.user_details, public.user_account",
            "tasks.max": "1",
            "topic.creation.default.cleanup.policy": "delete",
            "topic.creation.default.partitions": "1",
            "topic.creation.default.replication.factor": "1",
            "topic.creation.default.retention.ms": "604800000",
            "topic.creation.enable": "true",
            "topic.prefix": "cdc",
            "database.history.skip.unparseable.ddl": "true",
            "value.converter": "io.confluent.connect.avro.AvroConverter",
            "key.converter": "io.confluent.connect.avro.AvroConverter",
            "value.converter.schema.registry.url": "http://schema-registry:8081",
            "key.converter.schema.registry.url": "http://schema-registry:8081",
            "transforms": "unwrap",
            "transforms.unwrap.type": "io.debezium.transforms.ExtractNewRecordState",
            "snapshot.mode": "initial"
        }
    }'





