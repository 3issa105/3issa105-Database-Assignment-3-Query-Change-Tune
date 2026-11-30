# Notes & Execution Plan Analysis

---

## Task 1

- **Approach:** Used a session-scoped local temporary table (`#LateInvoices`) populated with `SELECT ... INTO #LateInvoices` so the Finance Manager gets an isolated working list without modifying `finance.Invoices`.
- **Priority rules:** Added `Priority` (`Urgent` when more than two months overdue or remaining balance > 10,000; `Medium` when more than one month overdue; otherwise `Low`), then ordered by priority tier (`Urgent` first) and `RemainingAmount DESC`.

---

## Task 2

- **Approach:** Inserted the `DSAI` department, `DSAI-101` course (3 credit hours, passing score 60), `Summer 2027` term (`2027-06-15` to `2027-08-31`, registration `2027-05-01` to `2027-06-10`), global student announcement (`SectionId = NULL`, published status `2`), and `TEACHING_ASSISTANT` role.
- All foreign keys (`DepartmentId`, `CreatedByUserId`) were resolved via scalar subqueries without `JOIN`s.

---

## Task 3

- **Sequence object:** Created `finance.SeqLabInvoiceNumber` (`BIGINT`, `START WITH 1`, `INCREMENT BY 1`) so invoice numbers stay sequential across independent applications and tables.
- **3.3 Rollback behavior:** Sequences are **non-transactional**. Calling `NEXT VALUE FOR finance.SeqLabInvoiceNumber` inside a `BEGIN TRANSACTION ... ROLLBACK TRANSACTION` block consumed number `2`; when the transaction rolled back, the sequence did **not** revert to `2`. The next call after rollback returned `3`, leaving a permanent gap. SQL Server does this by design so concurrent transactions never block each other waiting on sequence locks.

---

## Task 4

- **Approach:** Located the `Summer 2027` term ID and the most recent existing term ID (ordered by `StartDate DESC`, excluding Summer 2027) using scalar variables/subqueries, then copied all `760` sections in a single `INSERT INTO ... SELECT` statement without any `JOIN`.

---

## Task 5

All 24 queries target a single table per query with zero `JOIN`s and zero subqueries. Key edge cases handled:
- **5.3 (Leading/trailing spaces):** Plain `Email <> TRIM(Email)` misses trailing spaces because ANSI string comparisons (`=` / `<>`) ignore trailing spaces. Comparing `DATALENGTH(Email) <> DATALENGTH(TRIM(Email))` catches both leading and trailing whitespace.
- **5.4 (Lowercase check):** Database collation is `SQL_Latin1_General_CP1_CI_AS` (case-insensitive), so `COLLATE Latin1_General_CS_AS` is forced on both sides to detect uppercase characters.
- **5.8 (October 2026 payments):** Used a half-open range (`PaidAtUtc >= '2026-10-01' AND PaidAtUtc < '2026-11-01'`) instead of `BETWEEN` so late payments on 31 October (`23:59:59`) are included without pulling in `2026-11-01 00:00:00`.
- **5.9 (Cairo time):** Converted UTC timestamps via `AT TIME ZONE 'UTC' AT TIME ZONE 'Egypt Standard Time'` and filtered hour `< 5`.
- **5.13 (Invoice running number):** Some historical invoices end in alphanumeric tokens such as `HIST-2024-FALL-NB1000800`, so `TRY_CAST(... AS BIGINT)` converts numeric suffixes cleanly without failing on non-numeric suffixes.
- **5.19 (Percentage paid):** Wrapped denominator with `NULLIF(TotalAmount, 0)` so zero-total invoices never raise divide-by-zero errors.
- **5.21 & 5.22 (Pagination & latest 10):** Used keyset pagination (`WHERE Id > @LastSeenLogId ORDER BY Id ASC`) for constant-time paging on `operations.AuditLogs`. For 5.22, the colleague's query without `ORDER BY` is wrong because heap/clustered scan order is not guaranteed to match insertion/payment order — `ORDER BY PaidAtUtc DESC, Id DESC` is required.

---

## Task 6

### Pre-Run Prediction (Before Running the Query)
Looking at the query before running it:
1. I expected SQL Server to **scan `finance.Invoices`** (`Clustered Index Scan` on `PK_Invoices`), because there is no index on `DueAtUtc` or `(PaidAmount, TotalAmount)` and `PaidAmount < TotalAmount` compares two columns.
2. I expected it to **join first** with `[identity].StudentProfiles` (probably using a `Hash Match` join because ~200k+ unpaid overdue rows look too big for nested loops, or `Nested Loops` against `PK_StudentProfiles`), then **Sort** by `Remaining DESC`, then apply **`Top (15)`** at the end, running serially or in parallel.

### Measured Work (`STATISTICS IO, TIME`) and Actual Execution Plan

![STATISTICS IO and TIME](screenshots/task06/06_statistics_io_time.png)

![Actual Execution Plan](screenshots/task06/06_actual_plan.png)

#### Explaining Every Number in `STATISTICS IO` and `STATISTICS TIME`
- **`StudentProfiles`: Scan count `0`, logical reads `305`, physical reads `34`:**
  - `Scan count 0` means no range scan was performed — SQL Server performed point lookups (`Clustered Index Seek` per outer row, `ActualExecutions = 111`, reading ~3 pages per B-tree lookup = `305` logical reads in this run; `333` on the initial run).
  - `34` pages were fetched from disk into the buffer pool.
- **`Invoices`: Scan count `9`, logical reads `11007`, physical reads `3`, read-ahead reads `10462`:**
  - `Scan count 9` reflects 1 parallel scan coordinated across 8 worker threads (`1 + 8`).
  - `11,007` 8-KB pages (~86 MB) were read from memory/buffer pool across the full `PK_Invoices` clustered index (`700,001` rows checked).
  - `10,462` pages were asynchronously prefetched via read-ahead from disk.
- **`Worktable`: Scan count `0`, logical reads `0`, read-ahead reads `563`:**
  - Tempdb worktable activity created by the `Sort` operator spilling to disk (`SpillToTempDb`).
- **`CPU time = 687 ms`, `elapsed time = 146 ms`:**
  - Notice `CPU time` (`687 ms`) is higher than wall-clock `elapsed time` (`146 ms`). That happens because the query executed in parallel across **8 threads** (`DOP = 8`), so multiple CPU cores accumulated work simultaneously while finishing in 146 ms of wall time.

---

### Explaining Every Operator and Every Property Item

#### 1. `SELECT` (Root Statement / Plan Metadata)
![SELECT Properties](screenshots/task06/06_props_select.png)
- **What it represents:** The final result set metadata and query-level execution summary.
- **Properties:**
  - `StatementType`: `SELECT`.
  - `RetrievedFromCache`: `true` (plan was already cached from the previous run).
  - `StatementSubTreeCost`: `10.0598` (total estimated optimizer cost for the entire plan).
  - `StatementEstRows`: `15` (final expected output rows because of `TOP (15)`).
  - `StatementOptmLevel`: `FULL` (optimizer ran full cost-based optimization).
  - `CardinalityEstimationModelVersion`: `150` (SQL Server 2019 compatibility CE model).
  - `DegreeOfParallelism`: `8` (query ran across 8 parallel worker threads).
  - `MemoryGrant`: `36,096 KB` (~35.25 MB granted for the parallel `Sort`).
  - `CachedPlanSize`: `56 KB` (plan cache memory footprint).
  - `CompileTime` / `CompileCPU`: `7 ms` (`CompileMemory`: `648 KB`).
  - `QueryHash` / `QueryPlanHash`: `0xD484FABD4360370B` / `0xDEC6F04DCB93853B`.
  - `MemoryGrantInfo`: `SerialRequiredMemory = 512 KB`, `SerialDesiredMemory = 31,696 KB`, `RequiredMemory = 4,864 KB`, `DesiredMemory = 36,096 KB`, `RequestedMemory = 36,096 KB`, `GrantWaitTime = 0 ms`, `MaxQueryMemory = 205,520 KB`, `GrantedMemory = 36,096 KB`, `MaxUsedMemory = 36,096 KB` (used 100% of its grant and still needed more).
- **Missing Index Hint on `SELECT`:** SQL Server flagged a missing nonclustered index on `finance.Invoices (DueAtUtc) INCLUDE (InvoiceNumber, StudentId, TotalAmount, PaidAmount)` with estimated `62.8885%` impact.

#### 2. `Clustered Index Scan` (`finance.Invoices.[PK_Invoices]`, Node 7)
![Clustered Index Scan Properties](screenshots/task06/06_props_clustered_index_scan_invoices.png)
- **What it does & why chosen:** Reads every page of `PK_Invoices` in parallel across 8 threads and pushes down the residual `WHERE` filter (`DueAtUtc < SYSUTCDATETIME() AND PaidAmount < TotalAmount`) right at the scan level. SQL Server chose a scan because no index starts with `DueAtUtc` or covers the two-column inequality `PaidAmount < TotalAmount`.
- **Properties:**
  - `NodeId`: `7`, `PhysicalOp` / `LogicalOp`: `Clustered Index Scan`, `Parallel`: `1`.
  - `EstimateRows`: `205,177` (estimated surviving rows after filter) vs `ActualNumberOfRows`: `401,623` (nearly 2x higher than estimated!).
  - `EstimatedRowsRead` / `ActualRowsRead` / `TableCardinality`: `700,001` (every row in `Invoices` was touched).
  - `EstimateCPU`: `0.0962698`, `EstimateIO`: `7.71794`, `EstimatedTotalSubtreeCost`: `7.81421` (78% of query cost).
  - `AvgRowSize`: `62` bytes, `EstimatedExecutionMode`: `Row`.
  - `ActualExecutions`: `8` (8 parallel threads), `ActualLogicalReads`: `11,007`, `ActualElapsedms (max thread)`: `25 ms`, `ActualCPUms (sum threads)`: `184 ms`.
  - `Output List`: `InvoiceNumber`, `StudentId`, `DueAtUtc`, `TotalAmount`, `PaidAmount`.
  - `Object`: `[finance].[Invoices].[PK_Invoices] (Clustered)`, `Ordered`: `0` (unordered allocation/parallel scan).
  - `Predicate`: `[i].[DueAtUtc] < sysutcdatetime() AND [i].[PaidAmount] < [i].[TotalAmount]`.

#### 3. `Compute Scalar` (`Remaining`, Node 6)
![Compute Scalar Remaining Properties](screenshots/task06/06_props_compute_scalar_remaining.png)
- **What it does & why chosen:** Evaluates `Expr1002 = [i].[TotalAmount] - [i].[PaidAmount]` before the `Sort` because `ORDER BY Remaining DESC` depends on that expression.
- **Properties:**
  - `NodeId`: `6`, `Parallel`: `1`, `EstimateRows`: `205,177`, `EstimateCPU`: `0.00875001`, `EstimateIO`: `0`, `EstimatedTotalSubtreeCost`: `7.82296`, `AvgRowSize`: `71`, `EstimatedExecutionMode`: `Row`.
  - `Output List`: `InvoiceNumber`, `StudentId`, `DueAtUtc`, `Expr1002`.
  - `Defined: Expr1002`: `[i].[TotalAmount] - [i].[PaidAmount]`.

#### 4. `Sort` (`Top N Sort`, Node 5)
![Sort Properties](screenshots/task06/06_props_sort.png)
- **What it does & why chosen:** Sorts rows on `Expr1002 DESC` (`Remaining DESC`) on each of the 8 threads, keeping only the top 15 rows per thread (`ActualNumberOfRows = 111` total across 8 threads, ~14 rows per thread). SQL Server placed the sort **before** the join because `Invoices.StudentId` joins to the primary key `StudentProfiles.Id` (guaranteed 1-to-1 match, no duplicates or dropped rows), avoiding 401,623 pointless lookups.
- **Properties:**
  - `NodeId`: `5`, `PhysicalOp` / `LogicalOp`: `Sort`, `Parallel`: `1`, `Distinct`: `0`, `OrderBy`: `Expr1002 DESC`.
  - `EstimateRows`: `15` (with `TOP` row goal applied), `EstimateCPU`: `2.07736`, `EstimateIO`: `0.00140766`, `EstimatedTotalSubtreeCost`: `9.97873` (21% operator cost), `AvgRowSize`: `53`.
  - `ActualNumberOfRows`: `111`, `ActualExecutions`: `8`, `ActualElapsedms (max thread)`: `75 ms`, `ActualCPUms (sum threads)`: `582 ms`.
  - `Warning.SpillToTempDb`: `SpillLevel=1, SpilledThreadCount=8` — all 8 worker threads ran out of their memory grant slice and spilled intermediate sort runs once to `tempdb`.
  - `Warning.SortSpillDetails`: `GrantedMemoryKb=35328, UsedMemoryKb=35328, WritesToTempDb=2649, ReadsFromTempDb=2649`.

#### 5. `Clustered Index Seek` (`[identity].StudentProfiles.[PK_StudentProfiles]`, Node 8)
![Clustered Index Seek Properties](screenshots/task06/06_props_clustered_index_seek_studentprofiles.png)
- **What it does & why chosen:** Looks up `StudentNumber` by `sp.Id = i.StudentId` for each row coming out of the Sort. Because `PK_StudentProfiles` is clustered on `Id`, this is a single-row B-tree seek per outer row.
- **Properties:**
  - `NodeId`: `8`, `PhysicalOp` / `LogicalOp`: `Clustered Index Seek`, `Parallel`: `1`.
  - `EstimateRows`: `1`, `EstimatedRowsRead`: `1`, `EstimateCPU`: `0.0001581`, `EstimateIO`: `0.003125`, `EstimatedTotalSubtreeCost`: `0.0524707` (1% cost), `TableCardinality`: `419,597`.
  - `EstimateRebinds`: `15`, `EstimateRewinds`: `7.31078e-05`, `AvgRowSize`: `26`.
  - `ActualNumberOfRows`: `111`, `ActualExecutions`: `111`, `ActualRowsRead`: `111`, `ActualLogicalReads`: `333` (3 pages per seek * 111 seeks).
  - `Object`: `[identity].[StudentProfiles].[PK_StudentProfiles] (Clustered)`, `Ordered`: `1`, `ScanDirection`: `FORWARD`.
  - `SeekPredicate`: `Id = [i].[StudentId]`.

#### 6. `Nested Loops` (`Inner Join`, Node 3)
![Nested Loops Properties](screenshots/task06/06_props_nested_loops.png)
- **What it does & why chosen:** For each of the 111 rows from the `Sort` (outer input), probes `PK_StudentProfiles` (inner input) to attach `StudentNumber`. With only ~15 rows per thread expected, `Nested Loops` is far cheaper than scanning `StudentProfiles` (419,597 rows) for a `Hash Match`.
- **Properties:**
  - `NodeId`: `3`, `Parallel`: `1`, `Optimized`: `0`, `EstimateRows`: `15`, `EstimateCPU`: `0.107205`, `EstimateIO`: `0`, `EstimatedTotalSubtreeCost`: `10.0312`, `AvgRowSize`: `62`.
  - `ActualNumberOfRows`: `111`, `ActualExecutions`: `8`, `ActualElapsedms (max thread)`: `75 ms`, `ActualCPUms (sum threads)`: `583 ms`.
  - `OuterReferences`: `StudentId, Expr1006`.

#### 7. `Parallelism (Gather Streams)` (Node 2)
![Parallelism Gather Streams Properties](screenshots/task06/06_props_parallelism_gather_streams.png)
- **What it does & why chosen:** Merges the 8 parallel sorted streams back into a single ordered stream (`Expr1002 DESC`) on thread 0 so the final `Top (15)` can pick the true global top 15 rows.
- **Properties:**
  - `NodeId`: `2`, `Parallel`: `1`, `EstimateRows`: `15`, `EstimateCPU`: `0.0286013`, `EstimateIO`: `0`, `EstimatedTotalSubtreeCost`: `10.0598`, `AvgRowSize`: `62`.
  - `ActualNumberOfRows`: `15` (stopped pulling once `Top` got 15 rows), `ActualExecutions`: `1`, `ActualElapsedms`: `76 ms`.

#### 8. `Top` (`TOP 15`, Node 1)
![Top Properties](screenshots/task06/06_props_top.png)
- **What it does & why chosen:** Cuts off execution after receiving the first 15 rows from `Gather Streams` (`TopExpression = (15)`).
- **Properties:**
  - `NodeId`: `1`, `Parallel`: `0`, `EstimateRows`: `15`, `EstimateCPU`: `1.5e-06`, `EstimateIO`: `0`, `EstimatedTotalSubtreeCost`: `10.0598`, `AvgRowSize`: `62`.
  - `ActualNumberOfRows`: `15`, `ActualExecutions`: `1`, `ActualElapsedms`: `76 ms`, `TopExpression`: `(15)`.

#### 9. `Compute Scalar` (`Urgency`, Node 0)
![Compute Scalar Urgency Properties](screenshots/task06/06_props_compute_scalar_urgency.png)
- **What it does & why chosen:** Evaluates the `CASE WHEN DueAtUtc < DATEADD(DAY, -60, SYSUTCDATETIME()) THEN 'Urgent' ELSE 'Normal' END` expression **last**, only 15 times instead of 401,623 times, because `ORDER BY` does not depend on `Urgency`.
- **Properties:**
  - `NodeId`: `0`, `Parallel`: `0`, `EstimateRows`: `15`, `EstimateCPU`: `1.5e-06`, `EstimateIO`: `0`, `EstimatedTotalSubtreeCost`: `10.0598`, `AvgRowSize`: `61`.
  - `Output List`: `InvoiceNumber`, `StudentNumber`, `Expr1002`, `Expr1003`.
  - `Defined: Expr1003`: `CASE WHEN [i].[DueAtUtc]<dateadd(day,(-60),sysutcdatetime()) THEN 'Urgent' ELSE 'Normal' END`.

### Where My Pre-Run Guess Was Wrong
1. **Join vs. Sort order:** I expected SQL Server to join `Invoices` and `StudentProfiles` first and sort at the end. Instead, SQL Server pushed `Sort` **before** `Nested Loops`, cutting `StudentProfiles` lookups from `401,623` down to `111`.
2. **Join type:** Because only ~15 rows per thread survive the pushed-down `Sort`, SQL Server chose `Nested Loops` + `Clustered Index Seek` instead of a `Hash Match` join.
3. **Parallelism & Spill:** I did not anticipate that all 8 parallel threads would spill the `Sort` to `tempdb` (`SpillLevel = 1`, 2,649 pages written/read) due to underestimating surviving rows (`205,177` estimated vs `401,623` actual).
4. **Deferred `Urgency` calculation:** SQL Server split the two `Compute Scalar` operators — computing `Remaining` before `Sort` and deferring `Urgency` until after `Top (15)`.

---

## Task 7

### Logical Reads & Plan Comparison Summary

| # | Problem | Fix | Logical Reads Before | Logical Reads After |
|---|---------|-----|----------------------|---------------------|
| 7.1 | `YEAR(CreatedAtUtc)` and `MONTH(CreatedAtUtc)` prevent index seek on `IX_Users_CreatedAtUtc` | Half-open range `>= '2026-03-01'` and `< '2026-04-01'` | 4,623 | 77 |
| 7.2 | `DATEDIFF(DAY, PaidAtUtc, ...)` wraps column, forcing full scan of `IX_Payments_PaidAtUtc` | Compute cutoff date on constant side (`PaidAtUtc >= DATEADD(DAY, -30, CAST(SYSUTCDATETIME() AS DATE))`) | 1,871 | 79 |
| 7.3 | `LEFT(LastName, 3) = N'Abd'` is non-SARGable | Prefix `LastName LIKE N'Abd%'` | 5,684 | 204 |
| 7.4 | `Id + 1 = 50001` forces Clustered Index Scan across 12M rows in `AuditLogs` | Isolate `Id` (`WHERE Id = 50000`) | 130,937 | 4 |
| 7.5 | `N'LAB-...'` (`NVARCHAR`) compared to `VARCHAR(30)` `InvoiceNumber` triggers `CONVERT_IMPLICIT` warning & index scan | Use `VARCHAR` literal (`'LAB-INV-2026-000001'`) | 3,428 | 6 |
| 7.6 | `UPPER(Email) = UPPER(@Email)` breaks seek even though DB collation (`SQL_Latin1_General_CP1_CI_AS`) is already case-insensitive | Compare `Email = @Email` directly | 4,626 | 3 |
| 7.7 | `(@LastName IS NULL OR LastName = @LastName)` forces one cached scan plan safe for `NULL` | Add `OPTION (RECOMPILE)` so optimizer uses runtime value | 5,684 | 189 |
| 7.8 | `SUBSTRING(Email, 1, 8) = N'academic'` forces full index scan + key lookup | Prefix `Email LIKE N'academic%'` seeks covering `IX_Users_Email` | 4,626 | 4 |

### Before & After Plans

**7.1**
![7.1 Before](screenshots/task07/7.1_before.png)
![7.1 After](screenshots/task07/7.1_after.png)

**7.2**
![7.2 Before](screenshots/task07/7.2_before.png)
![7.2 After](screenshots/task07/7.2_after.png)

**7.3**
![7.3 Before](screenshots/task07/7.3_before.png)
![7.3 After](screenshots/task07/7.3_after.png)

**7.4**
![7.4 Before](screenshots/task07/7.4_before.png)
![7.4 After](screenshots/task07/7.4_after.png)

**7.5**
![7.5 Before](screenshots/task07/7.5_before.png)
![7.5 After](screenshots/task07/7.5_after.png)

**7.6**
![7.6 Before](screenshots/task07/7.6_before.png)
![7.6 After](screenshots/task07/7.6_after.png)

**7.7**
![7.7 Before](screenshots/task07/7.7_before.png)
![7.7 After](screenshots/task07/7.7_after.png)

**7.8**
![7.8 Before](screenshots/task07/7.8_before.png)
![7.8 After](screenshots/task07/7.8_after.png)

---

## Task 8

### Spill to `tempdb` (Before)
![Task 8 Sort Spill Warning](screenshots/task08/08_spill_warning.png)

- **What happened:** Sorting `30,000` wide rows (`SortKey` + `Payload`) triggered a `Sort` warning with **`SpillLevel = 2`**, writing `4,950` pages to `tempdb` and reading `4,950` pages back (`Worktable read-ahead reads: 4958`, elapsed time: `357 ms`).
- **Why it happened:** Initially, `FilterKey = 1` had only `100` rows out of `30,000`, and statistics were updated while that was true. After disabling `sp_autostats` on `dbo.SortSpillDemo` and inserting `29,900` more `FilterKey = 1` rows, the optimizer still used the stale histogram and estimated only **`199.667` rows**. Based on that tiny estimate, SQL Server granted only **`1,024 KB` (1 MB)** of sort memory — far too small for 30,000 wide rows.
- **What `SpillLevel` means:**
  - `SpillLevel = 1`: data exceeded granted memory and spilled to `tempdb`, and all spilled runs were merged in a single pass.
  - `SpillLevel = 2`: so little memory was granted relative to the data volume that even merging the spilled runs exceeded available memory and required **multiple merge passes** through `tempdb`.
- **Why spilling is slow:** Instead of sorting in RAM at memory speed, SQL Server has to allocate pages in `tempdb`, serialize buffers out to disk/tempdb data files, and read them back in multiple passes (adding I/O wait, buffer churn, and `tempdb` allocation contention).

### Fixed Plan (After)
![Task 8 Fixed No Warning](screenshots/task08/08_fixed_no_warning.png)

- **Fix:** Re-enabled auto-statistics, ran `UPDATE STATISTICS dbo.SortSpillDemo WITH FULLSCAN`, and recompiled the query. With accurate statistics (`EstimateRows = 30,000`), SQL Server granted **`32,000 KB`** (`MaxUsedMemory = 23,832 KB`), the sort completed 100% in memory (`Worktable` reads = `0`), elapsed time dropped from `357 ms` to `174 ms`, and the spill warning disappeared.

---

## Task 9

### 1. `DISTINCT` on an Unindexed Column (`Category`)
![Distinct on Unindexed Column](screenshots/task09/09_distinct_no_index.png)

- **Operator used:** **`Hash Match (Aggregate)`**.
- **How it works:** Because `Category` has no index and arrives unsorted from `Clustered Index Scan`, SQL Server builds an in-memory hash table keyed by `Category`. Each incoming row is hashed; if the bucket does not already contain that value, it is inserted and output, otherwise the duplicate is discarded.
- **Cheaper alternative & what the data needs:** SQL Server has **`Stream Aggregate`**, which removes duplicates with almost zero extra memory (`O(1)` workspace) by comparing each incoming row only against the previous row and emitting a row whenever the value changes. For SQL Server to pick `Stream Aggregate` without adding an extra `Sort` operator, the input stream must already be **pre-sorted by `Category`** — for example, by creating a nonclustered index on `(Category)`.

### 2. `DISTINCT` on a Unique Column (`Id`)
![Distinct on Unique Column](screenshots/task09/09_distinct_unique_column.png)

- **Plan obtained:** A single **`Clustered Index Scan`** with **no `Hash Match`, no `Stream Aggregate`, and no `Sort`** (`MemoryGrant = 0 KB`). Because `Id` is the `PRIMARY KEY`, SQL Server knows every row is already guaranteed to be unique at compile time and removes the `DISTINCT` operation completely.

---

## Task 10

### Numbers (`INT` / `BIGINT`) vs. GUIDs (`UNIQUEIDENTIFIER`) for IDs

| Criterion | Sequential Numbers (`INT` / `BIGINT` `IDENTITY` or `SEQUENCE`) | GUIDs (`UNIQUEIDENTIFIER`) |
|---|---|---|
| **Storage size** | 4 bytes (`INT`) or 8 bytes (`BIGINT`). | 16 bytes (4x `INT`, 2x `BIGINT`). |
| **Clustered index & fragmentation** | Always append at the end of the B-tree -> minimal page splits and compact index pages. | Random `NEWID()` inserts into random pages -> severe fragmentation, frequent 50/50 page splits, and poor buffer pool density (`NEWSEQUENTIALID()` or UUIDv7 avoids most fragmentation). |
| **Nonclustered index overhead** | Small clustered key repeated inside every nonclustered index. | 16-byte clustering key bloats every nonclustered index on the table and slows range scans. |
| **Multi-node / offline generation** | Requires central database coordination (`IDENTITY` / `SEQUENCE`) or partitioned ranges. | Can be generated independently by clients, microservices, or offline apps without collisions. |
| **Security / enumeration** | Predictable sequential IDs (`/invoices/1001`, `/1002`) expose volume and encourage ID scraping if authorization is weak. | Unguessable random IDs prevent enumeration in public URLs. |

**When to choose which:**
- **Use `INT` / `BIGINT` as the clustered `PRIMARY KEY`** for almost all relational tables in SQL Server (smaller rows, faster joins, higher cache efficiency, zero random page splits).
- **Use `UNIQUEIDENTIFIER`** when IDs must be generated offline/across distributed shards before hitting the database, when merging data from multiple disconnected databases, or as a **separate nonclustered unique `PublicId` column** exposed in external APIs while keeping `BIGINT` as the internal clustered PK and FK target.

---

## Task 11

- **11.1–11.3:** Raised `DSAI` courses' `PassingScore` to `65.00`, assigned letter grades (`A`/`B`/`C`/`D`/`F`) to all `453,577` finished enrollments (`IsFinal = 1`) with a `FinalScore`, and deleted the `TEACHING_ASSISTANT` role.
- **11.4 & 11.5:** Created `finance.PaymentStaging`, loaded 3 rows, emptied it with `TRUNCATE TABLE` (minimally logged page deallocation rather than row-by-row `DELETE`), then safely dropped `finance.PaymentStaging` and `dbo.SortSpillDemo` with `DROP TABLE IF EXISTS`.

---

## Task 12

- **12.1:** Updated `DSAI` course pass marks to `70.00` and captured `CourseId`, `OldPassMark`, `NewPassMark`, `SYSUTCDATETIME()`, and `ORIGINAL_LOGIN()` into `academic.PassMarkAudit` in a single atomic `UPDATE ... OUTPUT ... INTO` statement.
- **12.2:** Archived and removed `3,330` announcements expired more than 6 months ago in a single `DELETE ... OUTPUT deleted.*, SYSUTCDATETIME() INTO communication.AnnouncementsArchive` statement.

---

## Task 13

- Built `dbo.WebsiteCourseCatalog` and wrote a single idempotent `MERGE` statement (`OUTPUT $action, ...`) that inserts new active courses, updates active courses when `Code`, `Title` (case-sensitive check), `CreditHours`, or visibility changed, and hides (`IsVisible = 0`) deactivated or removed courses without deleting them.
- **Verified across 3 runs:**
  - **Run 1:** Inserted `197` active courses.
  - **Test edits + Run 2:** Renamed `CS107` and deactivated `CS108` -> Run 2 applied exactly `2` updates (`CS107` title updated, `CS108` hidden with `IsVisible = 0`).
  - **Run 3:** `0` rows affected.
