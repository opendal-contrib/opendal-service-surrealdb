#!/usr/bin/env bash
# Copyright 2026 opendal-contrib authors
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
if [[ "$(uname -s)" != "Linux" || "$(uname -m)" != "x86_64" ]]; then
  echo "scripts/test-surrealdb.sh supports Linux x86_64 only" >&2
  exit 1
fi

if [[ -n "${TMPDIR:-}" && "${TMPDIR}" != /* ]]; then
  TMPDIR="$(cd "$TMPDIR" && pwd)"
  export TMPDIR
fi
tmp_dir="$(mktemp -d "${TMPDIR:-/tmp}/opendal-surrealdb-test.XXXXXX")"
tmp_dir="$(cd "$tmp_dir" && pwd)"

surreal_version="4.0.2"
surreal_sha256="e68d53a556a2ab6cfdba2a91caefc9914de9d4f851af969a234ecbd380c77f8c"
surreal_url="https://github.com/surrealdb/surrealdb/releases/download/v${surreal_version}/surreal-v${surreal_version}.linux-amd64.tgz"

server_pid=""
cleanup() {
  local status=$?
  trap - EXIT INT TERM HUP
  if [[ -n "$server_pid" ]] && kill -0 "$server_pid" 2>/dev/null; then
    kill "$server_pid" 2>/dev/null || true
    wait "$server_pid" 2>/dev/null || true
  fi
  if [[ $status -ne 0 && -s "$tmp_dir/server.log" ]]; then
    echo "SurrealDB server log:" >&2
    tail -n 100 "$tmp_dir/server.log" >&2 || true
  fi
  rm -rf "$tmp_dir"
  exit "$status"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
trap 'exit 129' HUP

mkdir -p "$tmp_dir/bin"
curl --fail --silent --show-error --location --retry 3 --retry-delay 2 --max-time 180 \
  --output "$tmp_dir/surrealdb.tgz" "$surreal_url"
echo "${surreal_sha256}  ${tmp_dir}/surrealdb.tgz" | sha256sum -c - >/dev/null
tar -xzf "$tmp_dir/surrealdb.tgz" -C "$tmp_dir/bin"
surreal="$tmp_dir/bin/surreal"
if [[ ! -x "$surreal" ]]; then
  echo "downloaded SurrealDB archive did not contain an executable surreal binary" >&2
  exit 1
fi

port="$(python3 - <<'PY'
import socket

with socket.socket() as sock:
    sock.bind(("127.0.0.1", 0))
    print(sock.getsockname()[1])
PY
)"
suffix="$(python3 -c 'import secrets; print(secrets.token_hex(8))')"
root_pass="$(python3 -c 'import secrets; print(secrets.token_hex(16))')"
db_user="opendal_${suffix}"
db_pass="$(python3 -c 'import secrets; print(secrets.token_hex(16))')"
namespace="opendal_${suffix}"
database="fixture"

"$surreal" start \
  --bind "127.0.0.1:${port}" \
  --user root \
  --pass "$root_pass" \
  --log warn \
  "surrealkv:${tmp_dir}/data" >"$tmp_dir/server.log" 2>&1 &
server_pid=$!

ready=0
for _ in $(seq 1 150); do
  if curl --fail --silent --show-error "http://127.0.0.1:${port}/health" >/dev/null 2>&1; then
    ready=1
    break
  fi
  if ! kill -0 "$server_pid" 2>/dev/null; then
    break
  fi
  sleep 0.1
done
if [[ $ready -ne 1 ]]; then
  echo "SurrealDB server did not become ready on loopback port ${port}" >&2
  exit 1
fi

cat >"$tmp_dir/setup.surql" <<SQL
DEFINE NAMESPACE IF NOT EXISTS ${namespace};
USE NS ${namespace};
DEFINE DATABASE IF NOT EXISTS ${database};
USE NS ${namespace} DB ${database};
DEFINE USER IF NOT EXISTS ${db_user} ON DATABASE PASSWORD '${db_pass}' ROLES OWNER;
DEFINE TABLE IF NOT EXISTS opendal_stored_format_key SCHEMALESS;
DEFINE TABLE IF NOT EXISTS opendal_stored_format_id SCHEMALESS;
DEFINE TABLE IF NOT EXISTS opendal_behavior_key SCHEMALESS;
DEFINE INDEX IF NOT EXISTS opendal_behavior_key_unique ON opendal_behavior_key FIELDS key UNIQUE;
DEFINE TABLE IF NOT EXISTS opendal_behavior_id SCHEMALESS;
SQL

curl --fail-with-body --silent --show-error --max-time 30 \
  --user "root:${root_pass}" \
  --header "Accept: application/json" \
  --header "Content-Type: text/plain" \
  --data-binary "@${tmp_dir}/setup.surql" \
  "http://127.0.0.1:${port}/sql" >"$tmp_dir/setup.json"
python3 - "$tmp_dir/setup.json" <<'PY'
import json
import sys

with open(sys.argv[1], encoding="utf-8") as file:
    results = json.load(file)
if not isinstance(results, list) or not results:
    raise SystemExit(f"unexpected SurrealDB setup response: {results!r}")
for index, result in enumerate(results):
    if result.get("status") != "OK":
        raise SystemExit(f"SurrealDB setup statement {index} failed: {result!r}")
PY

export OPENDAL_SURREALDB_USERNAME="$db_user"
export OPENDAL_SURREALDB_PASSWORD="$db_pass"
export OPENDAL_SURREALDB_NAMESPACE="$namespace"
export OPENDAL_SURREALDB_DATABASE="$database"

export OPENDAL_SURREALDB_CONNECTION_STRING="http://127.0.0.1:${port}"
cd "$repo_root"
cargo test --lib set_stores_numeric_arrays -- --ignored --nocapture

for scheme in http ws; do
  export OPENDAL_SURREALDB_CONNECTION_STRING="${scheme}://127.0.0.1:${port}"
  cargo test --test live -- --ignored --nocapture
done
