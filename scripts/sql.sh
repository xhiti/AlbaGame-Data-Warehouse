#!/usr/bin/env bash
#
# Build and test runner. Runs INSIDE the SQL Server container, where sqlcmd and
# the server live side by side:
#
#   docker compose exec -T mssql bash /workspace/scripts/sql.sh <command>
#
# Commands
#   wait    block until SQL Server accepts connections
#   build   create both databases, load the warehouse, build aggregates, run checks
#   test    run the assertion scripts and smoke-run the sample queries
#   etl     run the ETL again (incremental)
#   shell   open an interactive sqlcmd session on the warehouse
#
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# Newer images ship sqlcmd 18 (encrypts by default, hence -C); older ones ship 17.
if [[ -x /opt/mssql-tools18/bin/sqlcmd ]]; then
    SQLCMD=(/opt/mssql-tools18/bin/sqlcmd -C)
elif [[ -x /opt/mssql-tools/bin/sqlcmd ]]; then
    SQLCMD=(/opt/mssql-tools/bin/sqlcmd)
else
    echo "error: sqlcmd was not found in this image" >&2
    exit 127
fi

# Read by sqlcmd; keeps the password off the command line.
export SQLCMDPASSWORD="${MSSQL_SA_PASSWORD:?MSSQL_SA_PASSWORD is not set}"

# -b  stop with a non-zero exit code on the first error
# -I  SET QUOTED_IDENTIFIER ON, as SSMS does by default
# -f  read the scripts as UTF-8 (they contain Albanian characters)
# -W  trim trailing spaces from result sets
SQLCMD+=(-S localhost -U sa -b -I -f 65001 -W)

run_dir() {
    local dir="$1" file
    for file in "$dir"/*.sql; do
        echo "==> ${file#"$ROOT"/}"
        "${SQLCMD[@]}" -i "$file"
    done
}

case "${1:-}" in
    wait)
        for _ in $(seq 1 60); do
            if "${SQLCMD[@]}" -l 2 -Q "SELECT 1" >/dev/null 2>&1; then
                echo "SQL Server is ready."
                exit 0
            fi
            sleep 2
        done
        echo "error: SQL Server did not become ready within two minutes" >&2
        exit 1
        ;;
    build)
        for dir in 01_source 02_warehouse 03_etl 04_aggregates 05_data_quality; do
            run_dir "$ROOT/sql/$dir"
        done
        echo "Build complete."
        ;;
    test)
        run_dir "$ROOT/tests"
        run_dir "$ROOT/sql/06_analytics"
        echo "All tests passed."
        ;;
    etl)
        "${SQLCMD[@]}" -d AlbaGameDW -Q "EXEC etl.run_all;"
        ;;
    shell)
        exec "${SQLCMD[@]}" -d AlbaGameDW
        ;;
    *)
        echo "usage: sql.sh {wait|build|test|etl|shell}" >&2
        exit 64
        ;;
esac
