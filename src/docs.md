## Capabilities

Depending on its configuration and the backing system, this service can expose:

- [ ] create_dir
- [x] stat
- [x] read
- [x] write
- [x] delete
- [ ] list
- [ ] copy
- [ ] rename
- [ ] ~~presign~~

Inspect the effective capability set with [`opendal_core::Operator::info`] and
[`opendal_core::OperatorInfo::capability`] after building an operator.

## Configuration

Use [`crate::SurrealdbConfig`] for serializable configuration and this builder's
methods for direct construction. The field and method documentation defines
accepted values, defaults, and environment interaction.

`key_field` defaults to `key`. Writes use `INSERT ... ON DUPLICATE KEY UPDATE`,
so define a unique index on `key_field` for both the default `key` and any
custom field to overwrite existing records instead of inserting duplicates.
An explicit `key_field("id")` uses the record key, which needs no extra unique
index.

## Example

### Via Builder

```rust
use opendal_core::Operator;
use opendal_core::Result;
use opendal_service_surrealdb::Surrealdb;

#[tokio::main]
async fn main() -> Result<()> {
    let builder = Surrealdb::default()
        .root("/")
        .connection_string("ws://127.0.0.1:8000")
        .username("username")
        .password("password")
        .namespace("namespace")
        .database("database")
        .table("table")
        .key_field("key")
        .value_field("value");

    let op = Operator::new(builder)?;
    Ok(())
}
```

### Via URI

Register the `surrealdb` scheme with `OperatorRegistry` before using
`Operator::from_uri` or `Operator::via_iter`:

```rust
use opendal_core::{Operator, OperatorRegistry, Result};
use opendal_service_surrealdb::register_surrealdb_service;

fn from_uri() -> Result<Operator> {
    register_surrealdb_service(OperatorRegistry::get());
    Operator::from_uri("surrealdb://127.0.0.1:8000/project/app/cache")
}
```

The URI authority becomes the `ws://` `connection_string`; path segments map
to `namespace`, `database`, `table`, and an optional `root` in order.
