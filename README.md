I'm using Poetry for dependency management.
To do likewise run `poetry init` to initialize the process.

- Start the devcontainer using `Crtl+shift+P` on VS Code
- Create the necessary Postgres and ClickHouse tables. In this code you just have to run `poetry run python main.py`.
- Start the Debezium connector using running the bash script in this path `.devcontainer.scripts.debezium_connector.sh`.
- Start the ClickHouse sink connector using the bash script found in `devcontainer.scripts.clickhouse_connector.sh`.
- Confirm that data has moved from Postgres to clickHouse by doing inserts or updates.