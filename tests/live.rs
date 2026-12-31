// Licensed to the Apache Software Foundation (ASF) under one
// or more contributor license agreements.  See the NOTICE file
// distributed with this work for additional information
// regarding copyright ownership.  The ASF licenses this file
// to you under the Apache License, Version 2.0 (the
// "License"); you may not use this file except in compliance
// with the License.  You may obtain a copy of the License at
//
//   http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing,
// software distributed under the License is distributed on an
// "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY
// KIND, either express or implied.  See the License for the
// specific language governing permissions and limitations
// under the License.

use std::env;
use std::time::SystemTime;
use std::time::UNIX_EPOCH;

use opendal_core::EntryMode;
use opendal_core::ErrorKind;
use opendal_core::Operator;
use opendal_core::Result;
use opendal_service_surrealdb::Surrealdb;
use opendal_testkit::ReadAction;
use opendal_testkit::ReadChecker;
use opendal_testkit::WriteChecker;

fn setting(name: &str) -> String {
    env::var(format!("OPENDAL_SURREALDB_{name}")).unwrap_or_else(|err| {
        panic!(
            "OPENDAL_SURREALDB_{name} must be set for the SurrealDB fixture test: {err}; \
             run scripts/test-surrealdb.sh"
        )
    })
}

async fn exercise_operator(key_field: &str, table: &str) -> Result<()> {
    let op = Operator::new(
        Surrealdb::default()
            .connection_string(&setting("CONNECTION_STRING"))
            .username(&setting("USERNAME"))
            .password(&setting("PASSWORD"))
            .namespace(&setting("NAMESPACE"))
            .database(&setting("DATABASE"))
            .table(table)
            .key_field(key_field),
    )?;

    let capability = op.info().capability();
    assert!(capability.read(), "{key_field}: read must be advertised");
    assert!(capability.stat(), "{key_field}: stat must be advertised");
    assert!(capability.write(), "{key_field}: write must be advertised");
    assert!(
        capability.delete(),
        "{key_field}: delete must be advertised"
    );

    let unique = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .expect("system clock must be after the Unix epoch")
        .as_nanos();
    let path = format!(
        "opendal-live-{key_field}-{}-{unique}/object.bin",
        std::process::id()
    );

    let initial = WriteChecker::new(vec![1024, 2048, 317]);
    let initial_len: usize = initial.chunks().iter().map(|chunk| chunk.len()).sum();
    let mut writer = op.writer(&path).await?;
    for chunk in initial.chunks() {
        writer.write(chunk.clone()).await?;
    }
    let written = writer.close().await?;
    assert_eq!(written.mode(), EntryMode::FILE);
    assert_eq!(written.content_length(), initial_len as u64);

    let meta = op.stat(&path).await?;
    assert_eq!(meta.mode(), EntryMode::FILE);
    assert_eq!(meta.content_length(), initial_len as u64);
    let actual = op.read(&path).await?;
    assert_eq!(actual.len(), initial_len, "{key_field}: full read length");
    initial.check(actual.to_bytes().as_ref());

    let mut overwrite = ReadChecker::new(4097);
    let overwrite_data = overwrite.data();
    op.write(&path, overwrite_data.to_vec()).await?;

    let meta = op.stat(&path).await?;
    assert_eq!(meta.mode(), EntryMode::FILE);
    assert_eq!(meta.content_length(), overwrite_data.len() as u64);
    let actual = op.read(&path).await?;
    assert_eq!(
        actual.len(),
        overwrite_data.len(),
        "{key_field}: overwritten read length"
    );
    assert_eq!(actual.to_bytes().as_ref(), overwrite_data.as_ref());

    let reader = op.reader(&path).await?;
    let ranges = [(0, 1), (17, 513), (2048, 1024), (4096, 1), (4097 - 37, 37)];
    let actions: Vec<ReadAction> = ranges
        .iter()
        .map(|&(offset, size)| ReadAction::Read(offset, size))
        .collect();
    overwrite.check(reader.clone(), &actions).await;
    for (offset, size) in ranges {
        let actual = reader.read(offset as u64..(offset + size) as u64).await?;
        assert_eq!(
            actual.len(),
            size,
            "{key_field}: range {offset}..{} must return exact length",
            offset + size
        );
    }

    op.delete(&path).await?;
    assert_eq!(
        op.stat(&path).await.unwrap_err().kind(),
        ErrorKind::NotFound
    );
    assert_eq!(
        op.read(&path).await.unwrap_err().kind(),
        ErrorKind::NotFound
    );
    Ok(())
}

#[tokio::test]
#[ignore = "requires an isolated SurrealDB database and OPENDAL_SURREALDB_* configuration; run scripts/test-surrealdb.sh"]
async fn real_operator_write_overwrite_stat_range_and_delete() -> Result<()> {
    exercise_operator("key", "opendal_behavior_key").await?;
    exercise_operator("id", "opendal_behavior_id").await?;
    Ok(())
}
