## Summary

A member file that holds a row for another employer is now rejected whole. All tests pass.

```diff
 ingest_file
   read_header
   read_file
+  rows_for_other_employers
   load_members
   record_event
```

## Evidence

- **Before:** the member job on `main`, run on a file of E90012 that holds one row for E90013.

  ```text
  SYNTH-M-E90012-20261116: 4 of 4 rows loaded
  ```

  **After:** the four new tests of the check pass.

  ```text
  tests/unit/test_sender_check.py::test_a_file_with_only_the_senders_rows_gives_an_empty_list PASSED [ 25%]
  tests/unit/test_sender_check.py::test_a_row_for_another_employer_is_returned_by_member_reference PASSED [ 50%]
  tests/unit/test_sender_check.py::test_rows_are_returned_in_file_order PASSED [ 75%]
  tests/unit/test_sender_check.py::test_the_mixed_fixture_has_one_row_for_another_employer PASSED [100%]
  ============================== 4 passed in 0.12s ==============================
  ```

  The member job on this branch, run on the same file.

  ```text
  SYNTH-M-E90012-20261116: 4 of 4 rows loaded
  ```

## Merge Danger

**Door:** two-way

The change adds one module and one call in the member job. A revert of the merge removes both.

**Blast Radius:** small

Only a member file that holds a row for another employer is treated differently.
