USE LmsTrainingLab;
GO

-- 8.1 Setup demo table with stale statistics (expects ~200 rows, gets 30,000)
DROP TABLE IF EXISTS dbo.SortSpillDemo;
GO

CREATE TABLE dbo.SortSpillDemo (
    Id INT IDENTITY(1,1) NOT NULL PRIMARY KEY,
    FilterKey INT NOT NULL,
    Category VARCHAR(30) NOT NULL,
    SortKey NVARCHAR(200) NOT NULL,
    Payload NVARCHAR(400) NOT NULL
);
GO

;WITH Nums AS (
    SELECT 1 AS n
    UNION ALL
    SELECT n + 1 FROM Nums WHERE n < 30000
)
INSERT INTO dbo.SortSpillDemo (FilterKey, Category, SortKey, Payload)
SELECT
    CASE WHEN n <= 100 THEN 1 ELSE 2 END,
    CONCAT('CAT-', RIGHT('00' + CAST(n % 50 AS VARCHAR(2)), 2)),
    CONCAT(N'KEY-', RIGHT('000000' + CAST(1000000 - n AS VARCHAR(7)), 7)),
    REPLICATE(N'X', 350)
FROM Nums
OPTION (MAXRECURSION 0);
GO

-- Create statistics on FilterKey while FilterKey = 1 only has 100 rows, then disable auto-update
SELECT COUNT(*) AS InitialFilterKeyCount
FROM dbo.SortSpillDemo
WHERE FilterKey = 1;

UPDATE STATISTICS dbo.SortSpillDemo WITH FULLSCAN;
EXEC sp_autostats 'dbo.SortSpillDemo', 'OFF';
GO

-- Insert 29,900 more rows with FilterKey = 1 while statistics remain stale
;WITH Nums AS (
    SELECT 1 AS n
    UNION ALL
    SELECT n + 1 FROM Nums WHERE n < 29900
)
INSERT INTO dbo.SortSpillDemo (FilterKey, Category, SortKey, Payload)
SELECT
    1,
    CONCAT('CAT-', RIGHT('00' + CAST(n % 50 AS VARCHAR(2)), 2)),
    CONCAT(N'KEY-', RIGHT('000000' + CAST(1000000 - n AS VARCHAR(7)), 7)),
    REPLICATE(N'Y', 350)
FROM Nums
OPTION (MAXRECURSION 0);
GO

-- 8.2 Query with stale stats -> Sort receives 1,024 KB and spills to tempdb (SpillLevel 2)
SET STATISTICS IO, TIME ON;
GO

SELECT Id, SortKey, Payload
FROM dbo.SortSpillDemo
WHERE FilterKey = 1
ORDER BY SortKey;
GO

-- 8.3 Fix the cause: re-enable auto-stats and update statistics, then recompile/re-run
EXEC sp_autostats 'dbo.SortSpillDemo', 'ON';
UPDATE STATISTICS dbo.SortSpillDemo WITH FULLSCAN;
GO

SELECT Id, SortKey, Payload
FROM dbo.SortSpillDemo
WHERE FilterKey = 1
ORDER BY SortKey
OPTION (RECOMPILE);
GO

SET STATISTICS IO, TIME OFF;
GO
