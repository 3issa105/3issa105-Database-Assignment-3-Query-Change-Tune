# Database Assignment 3: Query, Change & Tune Data
**Simulation Academy - .NET Diploma (Cycle 1)**

- **Student Name:** Ahmed Mohamed Eissa
- **GitHub:** [@3issa105](https://github.com/3issa105)
- **Track:** Backend .NET
- **Branch:** `assignment/1-13`
- **Database:** `LmsTrainingLab`

## Repository Structure

- `sql/` — T-SQL solutions for Tasks 1–9 and 11–13 (`01_finance_meeting.sql` through `13_website_sync.sql`), with task numbers commented above every answer (`-- 1.1`, `-- 5.12`, etc.).
- `screenshots/` — Execution plans, `STATISTICS IO / TIME` output, and operator property panes for Tasks 6–9 (`task06/`, `task07/`, `task08/`, `task09/`).
- `NOTES.md` — Written answers and explanations for Tasks 1–13, including Task 6 operator/property analysis, Task 7 logical read comparisons, Task 8 tempdb spill analysis, Task 9 distinct operators, and Task 10 (ID strategy trade-offs).
- `submission/assignment/` — Submission index for the assignment deliverables.

## Notes

- No `JOIN` is used in any answer script (only the provided query analyzed in Task 6 contains `INNER JOIN`).
- In Task 5 (`05_management_reports.sql`), every query targets a single table with no `JOIN`s and no subqueries.

## Running the Scripts

Run the scripts sequentially against `LmsTrainingLab` in SSMS (or `sqlcmd -S . -E -C -I -d LmsTrainingLab -i sql/<file>.sql`):

1. `sql/01_finance_meeting.sql`
2. `sql/02_new_department.sql`
3. `sql/03_invoice_numbers.sql`
4. `sql/04_summer_timetable.sql`
5. `sql/05_management_reports.sql`
6. `sql/06_reading_the_plan.sql`
7. `sql/07_make_it_faster.sql`
8. `sql/08_sort_spill.sql`
9. `sql/09_one_of_each.sql`
10. `sql/11_end_of_semester.sql`
11. `sql/12_auditors.sql`
12. `sql/13_website_sync.sql`
