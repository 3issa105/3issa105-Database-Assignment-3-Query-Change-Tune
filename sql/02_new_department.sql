USE LmsTrainingLab;
GO

-- 2.1
INSERT INTO academic.Departments (Code, Name, Description)
VALUES ('DSAI', N'Data Science & Artificial Intelligence', N'Department of Data Science and Artificial Intelligence');
GO

-- 2.2
INSERT INTO academic.Courses (DepartmentId, Code, Title, Description, CreditHours, PassingScore)
VALUES (
    (SELECT Id FROM academic.Departments WHERE Code = 'DSAI'),
    'DSAI-101',
    N'Introduction to Data Analysis',
    N'Foundational concepts in data analysis, exploration, and visualization.',
    3.00,
    60.00
);
GO

-- 2.3
INSERT INTO delivery.AcademicTerms (
    AcademicYear,
    TermCode,
    Name,
    StartDate,
    EndDate,
    RegistrationStartDate,
    RegistrationEndDate,
    Status
)
VALUES (
    2027,
    'SUMMER',
    N'Summer 2027',
    '2027-06-15',
    '2027-08-31',
    '2027-05-01',
    '2027-06-10',
    1
);
GO

-- 2.4
INSERT INTO communication.Announcements (
    SectionId,
    Title,
    Body,
    PublishedAtUtc,
    ExpiresAtUtc,
    CreatedByUserId,
    Status
)
VALUES (
    NULL,
    N'Summer 2027 Registration Opens 1 May',
    N'Registration for the Summer 2027 term opens on 1 May 2027 and closes on 10 June 2027.',
    SYSUTCDATETIME(),
    '2027-06-11',
    (SELECT TOP (1) Id FROM [identity].Users ORDER BY Id),
    2
);
GO

-- 2.5
INSERT INTO [identity].Roles (Code, Name, Description)
VALUES ('TEACHING_ASSISTANT', N'Teaching Assistant', N'Supports instructors with labs, tutorials, and grading.');
GO
