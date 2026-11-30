USE LmsTrainingLab;
GO

-- 5.1
SELECT
    Code AS [Course Code],
    Title AS [Course Title],
    CreditHours AS [Credit Hours]
FROM academic.Courses
ORDER BY CreditHours DESC, Title ASC;
GO

-- 5.2
SELECT TOP (5)
    Id,
    StudentNumber,
    UserId,
    AdmissionDate
FROM [identity].StudentProfiles
ORDER BY NEWID();
GO

-- 5.3
-- '=' and '<>' ignore trailing spaces in SQL Server, so DATALENGTH catches both leading and trailing spaces
SELECT
    Id,
    Email
FROM [identity].Users
WHERE DATALENGTH(Email) <> DATALENGTH(TRIM(Email));
GO

-- 5.4
SELECT
    Id,
    Email
FROM [identity].Users
WHERE Email COLLATE Latin1_General_CS_AS <> LOWER(Email) COLLATE Latin1_General_CS_AS;
GO

-- 5.5
SELECT
    Id,
    Email
FROM [identity].Users
WHERE CHARINDEX('@', Email) <= 1
   OR CHARINDEX('.', SUBSTRING(Email, CHARINDEX('@', Email) + 1, LEN(Email))) = 0;
GO

-- 5.6
SELECT DISTINCT
    LOWER(SUBSTRING(Email, CHARINDEX('@', Email) + 1, LEN(Email))) AS EmailProvider
FROM [identity].Users
WHERE CHARINDEX('@', Email) > 0
ORDER BY EmailProvider ASC;
GO

-- 5.7
SELECT
    Id,
    Email,
    FirstName,
    LastName,
    LastLoginAtUtc
FROM [identity].Users
ORDER BY
    CASE WHEN LastLoginAtUtc IS NULL THEN 1 ELSE 0 END ASC,
    LastLoginAtUtc DESC;
GO

-- 5.8
SELECT
    Id,
    InvoiceId,
    Amount,
    CurrencyCode,
    PaidAtUtc
FROM finance.Payments
WHERE PaidAtUtc >= '2026-10-01'
  AND PaidAtUtc < '2026-11-01'
ORDER BY PaidAtUtc ASC;
GO

-- 5.9
SELECT
    Id,
    InvoiceId,
    Amount,
    CurrencyCode,
    PaidAtUtc AT TIME ZONE 'UTC' AT TIME ZONE 'Egypt Standard Time' AS PaidAtCairo
FROM finance.Payments
WHERE PaidAtUtc IS NOT NULL
  AND DATEPART(HOUR, PaidAtUtc AT TIME ZONE 'UTC' AT TIME ZONE 'Egypt Standard Time') >= 0
  AND DATEPART(HOUR, PaidAtUtc AT TIME ZONE 'UTC' AT TIME ZONE 'Egypt Standard Time') < 5
ORDER BY PaidAtCairo ASC;
GO

-- 5.10
SELECT
    Id,
    SectionId,
    SessionDate,
    StartsAtUtc,
    EndsAtUtc,
    Topic
FROM attendance.AttendanceSessions
WHERE DATENAME(WEEKDAY, SessionDate) = 'Friday'
ORDER BY SessionDate, StartsAtUtc;
GO

-- 5.11
SELECT
    Id,
    FirstName,
    LastName,
    PhoneNumber
FROM [identity].Users
WHERE PhoneNumber LIKE '01[0125][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]'
   OR PhoneNumber LIKE '+201[0125][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]';
GO

-- 5.12
SELECT
    Id,
    FirstName,
    LastName,
    CASE
        WHEN PhoneNumber IS NULL THEN NULL
        WHEN LEN(PhoneNumber) <= 5 THEN PhoneNumber
        ELSE LEFT(PhoneNumber, 3) + REPLICATE('*', LEN(PhoneNumber) - 5) + RIGHT(PhoneNumber, 2)
    END AS MaskedPhone
FROM [identity].Users
WHERE PhoneNumber IS NOT NULL;
GO

-- 5.13
SELECT
    Id,
    InvoiceNumber,
    TRY_CAST(RIGHT(InvoiceNumber, CHARINDEX('-', REVERSE(InvoiceNumber)) - 1) AS BIGINT) AS RunningNumber
FROM finance.Invoices
WHERE CHARINDEX('-', InvoiceNumber) > 0
ORDER BY RunningNumber ASC;
GO

-- 5.14
SELECT
    Id,
    Title,
    CASE
        WHEN EstimatedMinutes IS NULL THEN 'Not set'
        ELSE CONCAT(EstimatedMinutes / 60, ' h ', EstimatedMinutes % 60, ' min')
    END AS LessonLength
FROM content.Lessons;
GO

-- 5.15
SELECT
    Id,
    SectionId,
    Title,
    Body,
    PublishedAtUtc
FROM communication.Announcements
WHERE Title LIKE '%[%]%'
   OR Body LIKE '%[%]%';
GO

-- 5.16
SELECT TOP (5) WITH TIES
    Id,
    InvoiceNumber,
    StudentId,
    TotalAmount,
    PaidAmount,
    CurrencyCode
FROM finance.Invoices
ORDER BY TotalAmount DESC;
GO

-- 5.17
SELECT TOP (10) PERCENT
    Id,
    InvoiceId,
    Amount,
    CurrencyCode,
    PaidAtUtc
FROM finance.Payments
ORDER BY Amount DESC;
GO

-- 5.18
SELECT
    Id,
    CourseId,
    TermId,
    SectionCode,
    Location
FROM delivery.Sections
WHERE Location <> N'Hall A'
   OR Location IS NULL;
GO

-- 5.19
SELECT
    Id,
    InvoiceNumber,
    TotalAmount,
    PaidAmount,
    TotalAmount - PaidAmount AS AmountOwed,
    CASE
        WHEN PaidAmount = 0 THEN 'Not Paid'
        ELSE 'Partially Paid'
    END AS PaymentState,
    CASE
        WHEN DueAtUtc < SYSUTCDATETIME() THEN 'Overdue'
        ELSE 'Not Overdue'
    END AS OverdueState,
    CAST(ISNULL(ROUND(PaidAmount * 100.0 / NULLIF(TotalAmount, 0), 1), 0.0) AS DECIMAL(5, 1)) AS PercentagePaid
FROM finance.Invoices
WHERE PaidAmount < TotalAmount
ORDER BY AmountOwed DESC;
GO

-- 5.20
SELECT
    Id,
    Email,
    FirstName,
    LastName,
    CreatedAtUtc
FROM [identity].Users
ORDER BY CreatedAtUtc DESC, Id DESC
OFFSET 40 ROWS FETCH NEXT 20 ROWS ONLY;
GO

-- 5.21
DECLARE @LastSeenLogId BIGINT = 10000;

SELECT TOP (50)
    Id,
    OccurredAtUtc,
    ActorUserId,
    ActionCode,
    EntitySchema,
    EntityName,
    EntityKey
FROM operations.AuditLogs
WHERE Id > @LastSeenLogId
ORDER BY Id ASC;
GO

-- 5.22
-- The colleague's query is NOT correct: SQL tables have no guaranteed physical order,
-- so TOP (10) without ORDER BY returns an arbitrary 10 rows rather than the latest 10 payments.
SELECT TOP (10)
    Id,
    InvoiceId,
    Amount,
    CurrencyCode,
    PaidAtUtc
FROM finance.Payments
WHERE PaidAtUtc IS NOT NULL
ORDER BY PaidAtUtc DESC, Id DESC;
GO

-- 5.23
SELECT DISTINCT TOP (10)
    UPPER(TRIM(Title)) AS LessonTitle,
    LEN(TRIM(Title)) AS TitleLength,
    CASE
        WHEN EstimatedMinutes IS NULL THEN 'Not set'
        WHEN EstimatedMinutes <= 15 THEN 'Quick'
        WHEN EstimatedMinutes <= 45 THEN 'Standard'
        ELSE 'Long'
    END AS DurationCategory
FROM content.Lessons
WHERE IsPublished = 1
  AND LEN(TRIM(Title)) > 40
ORDER BY TitleLength DESC;
GO

-- 5.24
SELECT DISTINCT TOP (12)
    CONVERT(CHAR(7), DueAtUtc, 120) AS DueMonth,
    CurrencyCode,
    CASE
        WHEN PaidAmount = 0 THEN 'Not Paid'
        ELSE 'Partially Paid'
    END AS PaymentState
FROM finance.Invoices
WHERE PaidAmount < TotalAmount
  AND DueAtUtc < SYSUTCDATETIME()
ORDER BY DueMonth DESC;
GO
