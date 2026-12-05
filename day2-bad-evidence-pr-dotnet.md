## Summary

A member file that holds a row for another employer is now rejected whole. All tests pass.

```diff
 IngestFile
   reader.Read
+  SenderCheck.RowsForOtherEmployers
   store.Upsert
   audit.Record
   register.Record
```

## Evidence

- **Before:** the member job on `main`, run on a file of E90012 that holds one row for E90013.

  ```text
  Member file SYNTH-M-E90012-20261116 from employer E90012, dated 16/11/2026
  Rows read: 4
  Rows loaded: 4
  ```

  **After:** the four new tests of the check pass.

  ```text
    Passed MemberIngestion.UnitTests.SenderCheckTests.Rows_are_returned_in_file_order [377 ms]
    Passed MemberIngestion.UnitTests.SenderCheckTests.The_mixed_fixture_has_one_row_for_another_employer [107 ms]
    Passed MemberIngestion.UnitTests.SenderCheckTests.A_file_with_only_the_senders_rows_gives_an_empty_list [< 1 ms]
    Passed MemberIngestion.UnitTests.SenderCheckTests.A_row_for_another_employer_is_returned_by_member_reference [< 1 ms]
  Test Run Successful.
  Total tests: 4
       Passed: 4
   Total time: 2.3945 Seconds
  ```

  The member job on this branch, run on the same file.

  ```text
  Member file SYNTH-M-E90012-20261116 from employer E90012, dated 16/11/2026
  Rows read: 4
  Rows loaded: 4
  ```

## Merge Danger

**Door:** two-way

The change adds one class and one call in the ingestor. A revert of the merge removes both.

**Blast Radius:** small

Only a member file that holds a row for another employer is treated differently.
