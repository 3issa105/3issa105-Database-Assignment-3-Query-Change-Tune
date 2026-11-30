USE LmsTrainingLab;
GO

-- Production indexes (run once)
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_Users_Email' AND object_id = OBJECT_ID('[identity].Users'))
    CREATE INDEX IX_Users_Email ON [identity].Users (Email) INCLUDE (FirstName, LastName);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_Users_LastName' AND object_id = OBJECT_ID('[identity].Users'))
    CREATE INDEX IX_Users_LastName ON [identity].Users (LastName) INCLUDE (FirstName, Email);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_Users_CreatedAtUtc' AND object_id = OBJECT_ID('[identity].Users'))
    CREATE INDEX IX_Users_CreatedAtUtc ON [identity].Users (CreatedAtUtc) INCLUDE (Email);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_Payments_PaidAtUtc' AND object_id = OBJECT_ID('finance.Payments'))
    CREATE INDEX IX_Payments_PaidAtUtc ON finance.Payments (PaidAtUtc) INCLUDE (InvoiceId, Amount);
IF NOT EXISTS (SELECT 1 FROM sys.indexes WHERE name = 'IX_Invoices_Number' AND object_id = OBJECT_ID('finance.Invoices'))
    CREATE INDEX IX_Invoices_Number ON finance.Invoices (InvoiceNumber);
GO

SET STATISTICS IO, TIME ON;
GO

-- 7.1
-- Slow: functions on CreatedAtUtc prevent an Index Seek
SELECT Id, Email
FROM [identity].Users
WHERE YEAR(CreatedAtUtc) = 2026
  AND MONTH(CreatedAtUtc) = 3;

-- Fast: SARGable half-open date range
SELECT Id, Email
FROM [identity].Users
WHERE CreatedAtUtc >= '2026-03-01'
  AND CreatedAtUtc < '2026-04-01';
GO

-- 7.2
-- Slow: DATEDIFF wraps PaidAtUtc and forces a scan
SELECT Id, InvoiceId, Amount
FROM finance.Payments
WHERE DATEDIFF(DAY, PaidAtUtc, SYSUTCDATETIME()) <= 30;

-- Fast: compute the boundary on the constant side
SELECT Id, InvoiceId, Amount
FROM finance.Payments
WHERE PaidAtUtc >= DATEADD(DAY, -30, CAST(SYSUTCDATETIME() AS DATE));
GO

-- 7.3
-- Slow: LEFT(LastName, 3) cannot seek IX_Users_LastName
SELECT Id, FirstName, LastName
FROM [identity].Users
WHERE LEFT(LastName, 3) = N'Abd';

-- Fast: prefix LIKE is SARGable
SELECT Id, FirstName, LastName
FROM [identity].Users
WHERE LastName LIKE N'Abd%';
GO

-- 7.4
-- Slow: arithmetic on Id forces a Clustered Index Scan on 12M rows
SELECT *
FROM operations.AuditLogs
WHERE Id + 1 = 50001;

-- Fast: move arithmetic to the constant
SELECT *
FROM operations.AuditLogs
WHERE Id = 50000;
GO

-- 7.5
-- Slow: NVARCHAR literal (N'...') causes implicit conversion on VARCHAR(30) InvoiceNumber
SELECT Id, TotalAmount, PaidAmount
FROM finance.Invoices
WHERE InvoiceNumber = N'LAB-INV-2026-000001';

-- Fast: VARCHAR literal matches column type with no implicit conversion
SELECT Id, TotalAmount, PaidAmount
FROM finance.Invoices
WHERE InvoiceNumber = 'LAB-INV-2026-000001';
GO

-- 7.6
-- Slow: UPPER() breaks SARGability even though database collation is already case-insensitive (_CI_AS)
DECLARE @Email NVARCHAR(320) = N'academic.office@northbridge.edu';
SELECT Id, FirstName, LastName
FROM [identity].Users
WHERE UPPER(Email) = UPPER(@Email);

-- Fast: direct equality uses IX_Users_Email seek
SELECT Id, FirstName, LastName
FROM [identity].Users
WHERE Email = @Email;
GO

-- 7.7
-- Slow: cached plan must stay safe for @LastName IS NULL, forcing a full scan
DECLARE @LastName NVARCHAR(100) = N'Hassan';
SELECT Id, FirstName, Email
FROM [identity].Users
WHERE (@LastName IS NULL OR LastName = @LastName);

-- Fast: OPTION (RECOMPILE) lets SQL Server specialize the plan for the actual runtime value
SELECT Id, FirstName, Email
FROM [identity].Users
WHERE (@LastName IS NULL OR LastName = @LastName)
OPTION (RECOMPILE);
GO

-- 7.8
-- Slow: SUBSTRING on Email prevents an Index Seek on IX_Users_Email
SELECT Id, FirstName, LastName
FROM [identity].Users
WHERE SUBSTRING(Email, 1, 8) = N'academic';

-- Fast: prefix LIKE seeks IX_Users_Email directly
SELECT Id, FirstName, LastName
FROM [identity].Users
WHERE Email LIKE N'academic%';
GO

SET STATISTICS IO, TIME OFF;
GO
