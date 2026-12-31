# opendal-service-surrealdb

[![CI](https://github.com/opendal-contrib/opendal-service-surrealdb/actions/workflows/ci.yml/badge.svg)](https://github.com/opendal-contrib/opendal-service-surrealdb/actions/workflows/ci.yml)
[![crates.io](https://img.shields.io/crates/v/opendal-service-surrealdb.svg)](https://crates.io/crates/opendal-service-surrealdb)
[![docs.rs](https://docs.rs/opendal-service-surrealdb/badge.svg)](https://docs.rs/opendal-service-surrealdb)
[![License](https://img.shields.io/badge/License-Apache_2.0-blue.svg)](https://github.com/opendal-contrib/opendal-service-surrealdb/blob/main/LICENSE)

`opendal-service-surrealdb` is an independently developed and released,
community-maintained SurrealDB service backend for Apache OpenDAL™. It is
derived from the Apache OpenDAL project and community-maintained outside the
Apache Software Foundation (ASF).

The Apache OpenDAL PMC does not maintain, audit, endorse, provide user support, or handle security/CVE reports for this project.

Apache OpenDAL, OpenDAL, and Apache are trademarks of the Apache Software Foundation.

The crate provides a key-value storage backend backed by SurrealDB for
applications built with the `opendal-core` crate.

## Compatibility

| `opendal-service-surrealdb` | `opendal-core` | Minimum Rust |
| :--- | :--- | :--- |
| 0.60.0 | 0.60.0 | 1.95 |

## Use with `opendal-core`

Add the split crates directly:

```shell
cargo add opendal-core opendal-service-surrealdb
```

Pass a configured service builder to `Operator::new`:

```rust
use opendal_core::{Operator, Result};
use opendal_service_surrealdb::Surrealdb;

fn build_operator(builder: Surrealdb) -> Result<Operator> {
    Operator::new(builder)
}
```

### URI registration

The crate provides registration for the `surrealdb` URI scheme. Call
`register_surrealdb_service(OperatorRegistry::get())` before scheme-driven
construction through `Operator::from_uri` or `Operator::via_iter`:

```rust
use opendal_core::{Operator, OperatorRegistry, Result};
use opendal_service_surrealdb::register_surrealdb_service;

fn from_uri() -> Result<Operator> {
    register_surrealdb_service(OperatorRegistry::get());
    Operator::from_uri("surrealdb://127.0.0.1:8000/project/app/cache")
}
```

The URI above sets `connection_string` to `ws://127.0.0.1:8000`, `namespace`
to `project`, `database` to `app`, and `table` to `cache`. Credentials can be
supplied in the URI userinfo or through the `username` and `password`
options, and other configuration fields can be supplied as query options or as
extra options to `Operator::from_uri`.

This service connects through the SurrealDB SDK and does not use OpenDAL's
`OperationContext` HTTP transport. When using a custom `key_field`, define a
unique index on that field so writes overwrite existing rows instead of
inserting duplicates.

## Testing

Run the default unit and doc tests with:

```shell
cargo test
```

The ignored live integration test runs against a real SurrealDB server. On
Linux x86_64, the fixture script downloads a checksum-verified SurrealDB 4.0.2
binary into a temporary directory, starts an isolated loopback server on a
random port with disposable SurrealKV data, provisions a database-scoped user,
tables, and the unique `key` index, runs the live test over both HTTP and
WebSocket connection strings, then removes all temporary files on exit:

```shell
./scripts/test-surrealdb.sh
```

The script also runs the ignored stored-format regression test. To run the
ignored tests against another server, set `OPENDAL_SURREALDB_CONNECTION_STRING`,
`OPENDAL_SURREALDB_USERNAME`, `OPENDAL_SURREALDB_PASSWORD`,
`OPENDAL_SURREALDB_NAMESPACE`, and `OPENDAL_SURREALDB_DATABASE` and initialize
the tables and unique index described above.

## Documentation

- [crates.io package](https://crates.io/crates/opendal-service-surrealdb)
- [Rust API documentation](https://docs.rs/opendal-service-surrealdb)
- [Repository](https://github.com/opendal-contrib/opendal-service-surrealdb)
- [Upstream Apache OpenDAL project](https://github.com/apache/opendal)

## License

Licensed under the Apache License, Version 2.0. See [LICENSE](https://github.com/opendal-contrib/opendal-service-surrealdb/blob/main/LICENSE) and [NOTICE](https://github.com/opendal-contrib/opendal-service-surrealdb/blob/main/NOTICE).
