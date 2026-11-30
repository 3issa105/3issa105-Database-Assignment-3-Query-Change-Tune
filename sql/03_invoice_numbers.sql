USE LmsTrainingLab;
GO

-- 3.1
CREATE SEQUENCE finance.SeqLabInvoiceNumber
    AS BIGINT
    START WITH 1
    INCREMENT BY 1;
GO

-- 3.2
DECLARE @NextSeq BIGINT = NEXT VALUE FOR finance.SeqLabInvoiceNumber;
DECLARE @InvoiceNumber VARCHAR(30) = CONCAT(
    'LAB-INV-',
    YEAR(SYSUTCDATETIME()),
    '-',
    RIGHT('000000' + CAST(@NextSeq AS VARCHAR(10)), 6)
);

INSERT INTO finance.Invoices (
    InvoiceNumber,
    StudentId,
    TermId,
    CurrencyCode,
    IssuedAtUtc,
    DueAtUtc,
    TotalAmount,
    PaidAmount,
    Status
)
VALUES (
    @InvoiceNumber,
    (SELECT TOP (1) Id FROM [identity].StudentProfiles ORDER BY Id),
    (SELECT TOP (1) Id FROM delivery.AcademicTerms ORDER BY StartDate DESC),
    'EGP',
    SYSUTCDATETIME(),
    DATEADD(DAY, 30, SYSUTCDATETIME()),
    4500.00,
    0.00,
    1
);

SELECT TOP (1)
    Id,
    InvoiceNumber,
    StudentId,
    TotalAmount,
    PaidAmount,
    CurrencyCode,
    DueAtUtc
FROM finance.Invoices
WHERE InvoiceNumber = @InvoiceNumber;
GO

-- 3.3
BEGIN TRANSACTION;
    SELECT NEXT VALUE FOR finance.SeqLabInvoiceNumber AS NumberTakenInsideTx;
ROLLBACK TRANSACTION;

SELECT NEXT VALUE FOR finance.SeqLabInvoiceNumber AS NextNumberAfterRollback;
GO
