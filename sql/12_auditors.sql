USE LmsTrainingLab;
GO

-- 12.1
DROP TABLE IF EXISTS academic.PassMarkAudit;
GO

CREATE TABLE academic.PassMarkAudit (
    AuditId INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    CourseId INT NOT NULL,
    OldPassMark DECIMAL(5,2) NOT NULL,
    NewPassMark DECIMAL(5,2) NOT NULL,
    ChangedAtUtc DATETIME2 NOT NULL,
    ChangedBy SYSNAME NOT NULL
);
GO

UPDATE academic.Courses
SET PassingScore = 70.00
OUTPUT
    inserted.Id,
    deleted.PassingScore,
    inserted.PassingScore,
    SYSUTCDATETIME(),
    ORIGINAL_LOGIN()
INTO academic.PassMarkAudit (
    CourseId,
    OldPassMark,
    NewPassMark,
    ChangedAtUtc,
    ChangedBy
)
WHERE DepartmentId = (
    SELECT Id
    FROM academic.Departments
    WHERE Code = 'DSAI'
);
GO

SELECT
    AuditId,
    CourseId,
    OldPassMark,
    NewPassMark,
    ChangedAtUtc,
    ChangedBy
FROM academic.PassMarkAudit;
GO

-- 12.2
DROP TABLE IF EXISTS communication.AnnouncementsArchive;
GO

CREATE TABLE communication.AnnouncementsArchive (
    OriginalAnnouncementId BIGINT NOT NULL PRIMARY KEY,
    SectionId BIGINT NULL,
    Title NVARCHAR(200) NOT NULL,
    Body NVARCHAR(MAX) NOT NULL,
    PublishedAtUtc DATETIME2 NULL,
    ExpiresAtUtc DATETIME2 NULL,
    CreatedByUserId BIGINT NOT NULL,
    CreatedAtUtc DATETIME2 NOT NULL,
    UpdatedAtUtc DATETIME2 NOT NULL,
    Status TINYINT NOT NULL,
    ArchivedAtUtc DATETIME2 NOT NULL
);
GO

DELETE FROM communication.Announcements
OUTPUT
    deleted.Id,
    deleted.SectionId,
    deleted.Title,
    deleted.Body,
    deleted.PublishedAtUtc,
    deleted.ExpiresAtUtc,
    deleted.CreatedByUserId,
    deleted.CreatedAtUtc,
    deleted.UpdatedAtUtc,
    deleted.Status,
    SYSUTCDATETIME()
INTO communication.AnnouncementsArchive (
    OriginalAnnouncementId,
    SectionId,
    Title,
    Body,
    PublishedAtUtc,
    ExpiresAtUtc,
    CreatedByUserId,
    CreatedAtUtc,
    UpdatedAtUtc,
    Status,
    ArchivedAtUtc
)
WHERE ExpiresAtUtc < DATEADD(MONTH, -6, SYSUTCDATETIME());
GO

SELECT COUNT(*) AS ArchivedAnnouncementsCount
FROM communication.AnnouncementsArchive;
GO
