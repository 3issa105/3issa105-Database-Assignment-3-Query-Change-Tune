USE LmsTrainingLab;
GO

-- 4.1
DECLARE @TargetTermId INT = (
    SELECT Id
    FROM delivery.AcademicTerms
    WHERE AcademicYear = 2027
      AND TermCode = 'SUMMER'
);

DECLARE @SourceTermId INT = (
    SELECT TOP (1) Id
    FROM delivery.AcademicTerms
    WHERE Id <> @TargetTermId
    ORDER BY StartDate DESC
);

INSERT INTO delivery.Sections (
    CourseId,
    TermId,
    SectionCode,
    Capacity,
    Location,
    DeliveryMode,
    Status
)
SELECT
    CourseId,
    @TargetTermId,
    SectionCode,
    Capacity,
    Location,
    DeliveryMode,
    Status
FROM delivery.Sections
WHERE TermId = @SourceTermId;

SELECT
    Id,
    CourseId,
    TermId,
    SectionCode,
    Capacity,
    Location,
    DeliveryMode,
    Status
FROM delivery.Sections
WHERE TermId = @TargetTermId
ORDER BY CourseId, SectionCode;
GO
