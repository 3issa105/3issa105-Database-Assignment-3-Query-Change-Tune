USE LmsTrainingLab;
GO

-- 11.1
UPDATE academic.Courses
SET PassingScore = 65.00
WHERE DepartmentId = (
    SELECT Id
    FROM academic.Departments
    WHERE Code = 'DSAI'
);
GO

-- 11.2
UPDATE delivery.Enrollments
SET FinalGrade = CASE
    WHEN FinalScore >= 90 THEN 'A'
    WHEN FinalScore >= 80 THEN 'B'
    WHEN FinalScore >= 70 THEN 'C'
    WHEN FinalScore >= 60 THEN 'D'
    ELSE 'F'
END
WHERE EnrollmentStatusId IN (
    SELECT Id
    FROM ref.EnrollmentStatuses
    WHERE IsFinal = 1
)
  AND FinalScore IS NOT NULL;
GO

-- 11.3
DELETE FROM [identity].Roles
WHERE Code = 'TEACHING_ASSISTANT';
GO

-- 11.4
DROP TABLE IF EXISTS finance.PaymentStaging;
GO

CREATE TABLE finance.PaymentStaging (
    StagingId INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    InvoiceId BIGINT NOT NULL,
    PaymentMethodId TINYINT NOT NULL,
    Amount DECIMAL(12,2) NOT NULL,
    CurrencyCode CHAR(3) NOT NULL,
    ExternalReference NVARCHAR(200) NULL,
    LoadedAtUtc DATETIME2 NOT NULL DEFAULT SYSUTCDATETIME()
);
GO

INSERT INTO finance.PaymentStaging (InvoiceId, PaymentMethodId, Amount, CurrencyCode, ExternalReference)
SELECT TOP (3)
    InvoiceId,
    PaymentMethodId,
    Amount,
    CurrencyCode,
    ExternalReference
FROM finance.Payments
ORDER BY Id ASC;
GO

SELECT COUNT(*) AS RowsBeforeTruncate
FROM finance.PaymentStaging;
GO

TRUNCATE TABLE finance.PaymentStaging;
GO

SELECT COUNT(*) AS RowsAfterTruncate
FROM finance.PaymentStaging;
GO

-- 11.5
DROP TABLE IF EXISTS finance.PaymentStaging;
DROP TABLE IF EXISTS dbo.SortSpillDemo;
GO
