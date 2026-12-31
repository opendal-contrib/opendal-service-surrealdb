# Changelog

All notable changes to this project are documented in this file.

## [Unreleased]

### Added

- Documented URI registration for the `surrealdb` scheme, including how the URI authority and path map to connection, namespace, database, table, and root settings.
- Documented the unique index required on `key_field` for overwrite semantics, including the `id` record-key alternative.
- Added isolated live SurrealDB integration coverage for HTTP and WebSocket connections and both `key` and `id` key fields.

### Changed

- Updated standalone Apache-2.0 `LICENSE` and `NOTICE` attribution plus package metadata and README links for the community-maintained repository.
