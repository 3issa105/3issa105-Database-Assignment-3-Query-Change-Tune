USE LmsTrainingLab;
GO

SET STATISTICS IO, TIME ON;
GO

-- 9.1 DISTINCT on an unindexed column (uses Hash Match Aggregate)
SELECT DISTINCT Category
FROM dbo.SortSpillDemo;
GO

-- 9.2 DISTINCT on a column that is already unique (PK Id -> DISTINCT is eliminated)
SELECT DISTINCT Id
FROM dbo.SortSpillDemo;
GO

SET STATISTICS IO, TIME OFF;
GO
