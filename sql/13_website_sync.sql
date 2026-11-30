USE LmsTrainingLab;
GO

-- 13.1 Build public website course catalog table
DROP TABLE IF EXISTS dbo.WebsiteCourseCatalog;
GO

CREATE TABLE dbo.WebsiteCourseCatalog (
    CourseId INT NOT NULL PRIMARY KEY,
    Code VARCHAR(30) NOT NULL,
    Title NVARCHAR(200) NOT NULL,
    CreditHours DECIMAL(4,2) NOT NULL,
    IsVisible BIT NOT NULL,
    LastSyncedAtUtc DATETIME2 NOT NULL
);
GO

-- 13.2 Run 1: initial sync using a single MERGE statement
MERGE dbo.WebsiteCourseCatalog AS tgt
USING academic.Courses AS src
   ON tgt.CourseId = src.Id
WHEN NOT MATCHED BY TARGET AND src.IsActive = 1 THEN
    INSERT (CourseId, Code, Title, CreditHours, IsVisible, LastSyncedAtUtc)
    VALUES (src.Id, src.Code, src.Title, src.CreditHours, 1, SYSUTCDATETIME())
WHEN MATCHED AND (
    (src.IsActive = 1 AND (
           tgt.Code <> src.Code
        OR tgt.Title COLLATE Latin1_General_CS_AS <> src.Title COLLATE Latin1_General_CS_AS
        OR tgt.CreditHours <> src.CreditHours
        OR tgt.IsVisible = 0
    ))
    OR (src.IsActive = 0 AND tgt.IsVisible = 1)
) THEN
    UPDATE SET
        tgt.Code = src.Code,
        tgt.Title = src.Title,
        tgt.CreditHours = src.CreditHours,
        tgt.IsVisible = src.IsActive,
        tgt.LastSyncedAtUtc = SYSUTCDATETIME()
WHEN NOT MATCHED BY SOURCE AND tgt.IsVisible = 1 THEN
    UPDATE SET
        tgt.IsVisible = 0,
        tgt.LastSyncedAtUtc = SYSUTCDATETIME()
OUTPUT
    $action AS SyncAction,
    inserted.CourseId,
    inserted.Code,
    deleted.Title AS OldTitle,
    inserted.Title AS NewTitle,
    deleted.IsVisible AS OldIsVisible,
    inserted.IsVisible AS NewIsVisible;
GO

-- 13.3 Test changes: rename one active course and deactivate another
UPDATE academic.Courses
SET Title = N'Operating Systems (Updated Edition)'
WHERE Code = 'CS107';

UPDATE academic.Courses
SET IsActive = 0
WHERE Code = 'CS108';
GO

-- Run 2: sync again (updates renamed course and hides deactivated course)
MERGE dbo.WebsiteCourseCatalog AS tgt
USING academic.Courses AS src
   ON tgt.CourseId = src.Id
WHEN NOT MATCHED BY TARGET AND src.IsActive = 1 THEN
    INSERT (CourseId, Code, Title, CreditHours, IsVisible, LastSyncedAtUtc)
    VALUES (src.Id, src.Code, src.Title, src.CreditHours, 1, SYSUTCDATETIME())
WHEN MATCHED AND (
    (src.IsActive = 1 AND (
           tgt.Code <> src.Code
        OR tgt.Title COLLATE Latin1_General_CS_AS <> src.Title COLLATE Latin1_General_CS_AS
        OR tgt.CreditHours <> src.CreditHours
        OR tgt.IsVisible = 0
    ))
    OR (src.IsActive = 0 AND tgt.IsVisible = 1)
) THEN
    UPDATE SET
        tgt.Code = src.Code,
        tgt.Title = src.Title,
        tgt.CreditHours = src.CreditHours,
        tgt.IsVisible = src.IsActive,
        tgt.LastSyncedAtUtc = SYSUTCDATETIME()
WHEN NOT MATCHED BY SOURCE AND tgt.IsVisible = 1 THEN
    UPDATE SET
        tgt.IsVisible = 0,
        tgt.LastSyncedAtUtc = SYSUTCDATETIME()
OUTPUT
    $action AS SyncAction,
    inserted.CourseId,
    inserted.Code,
    deleted.Title AS OldTitle,
    inserted.Title AS NewTitle,
    deleted.IsVisible AS OldIsVisible,
    inserted.IsVisible AS NewIsVisible;
GO

-- 13.4 Run 3: sync a third time (must change 0 rows)
MERGE dbo.WebsiteCourseCatalog AS tgt
USING academic.Courses AS src
   ON tgt.CourseId = src.Id
WHEN NOT MATCHED BY TARGET AND src.IsActive = 1 THEN
    INSERT (CourseId, Code, Title, CreditHours, IsVisible, LastSyncedAtUtc)
    VALUES (src.Id, src.Code, src.Title, src.CreditHours, 1, SYSUTCDATETIME())
WHEN MATCHED AND (
    (src.IsActive = 1 AND (
           tgt.Code <> src.Code
        OR tgt.Title COLLATE Latin1_General_CS_AS <> src.Title COLLATE Latin1_General_CS_AS
        OR tgt.CreditHours <> src.CreditHours
        OR tgt.IsVisible = 0
    ))
    OR (src.IsActive = 0 AND tgt.IsVisible = 1)
) THEN
    UPDATE SET
        tgt.Code = src.Code,
        tgt.Title = src.Title,
        tgt.CreditHours = src.CreditHours,
        tgt.IsVisible = src.IsActive,
        tgt.LastSyncedAtUtc = SYSUTCDATETIME()
WHEN NOT MATCHED BY SOURCE AND tgt.IsVisible = 1 THEN
    UPDATE SET
        tgt.IsVisible = 0,
        tgt.LastSyncedAtUtc = SYSUTCDATETIME()
OUTPUT
    $action AS SyncAction,
    inserted.CourseId,
    inserted.Code,
    deleted.Title AS OldTitle,
    inserted.Title AS NewTitle,
    deleted.IsVisible AS OldIsVisible,
    inserted.IsVisible AS NewIsVisible;
GO
