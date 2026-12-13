-- COVID-19 reporting | SQL Server 2016 SP1 or later
-- Run in SSMS against a portfolio database. Source tables are read-only.
USE [PortfolioProject2026];
GO
SET NOCOUNT ON;

-- 1. Is each location represented once per reporting day?
-- Convert before aggregating so imported text sorts numerically.
DROP TABLE IF EXISTS #Cases;
DROP TABLE IF EXISTS #Doses;

SELECT continent, location, CAST([date] AS date) AS report_date,
       CAST(population AS bigint) AS population,
       CAST(total_cases AS bigint) AS total_cases,
       CAST(total_deaths AS bigint) AS total_deaths,
       CAST(new_cases AS bigint) AS new_cases,
       CAST(new_deaths AS bigint) AS new_deaths
INTO #Cases
FROM dbo.CovidDeaths
WHERE continent IS NOT NULL AND continent <> '';

SELECT location, CAST([date] AS date) AS report_date,
       CAST(new_vaccinations AS bigint) AS new_doses
INTO #Doses
FROM dbo.CovidVaccinations;

-- Stop duplicate rows from multiplying counts during the join.
CREATE UNIQUE CLUSTERED INDEX ix_cases ON #Cases(location, report_date);
CREATE UNIQUE CLUSTERED INDEX ix_doses ON #Doses(location, report_date);

SELECT MIN(report_date) AS start_date, MAX(report_date) AS end_date,
       COUNT(DISTINCT location) AS locations, COUNT(*) AS location_days
FROM #Cases;

-- 2. How did cumulative reported outcomes evolve in the US?
SELECT report_date, total_cases, total_deaths, population,
       ROUND(100.0 * total_deaths / NULLIF(total_cases, 0), 2) AS case_fatality_pct,
       ROUND(100.0 * total_cases / NULLIF(population, 0), 2) AS cases_per_100
FROM #Cases
WHERE location = 'United States'
ORDER BY report_date;

-- 3. Which locations rank highest by volume and by population-adjusted burden?
-- Compare on one date. Show missing measures as NULL and exclude them from ranks.
DECLARE @as_of date = (SELECT MAX(report_date) FROM #Cases);
WITH snapshot_metrics AS (
    SELECT location, continent, report_date, population, total_cases, total_deaths,
           100.0 * total_cases / NULLIF(population, 0) AS cases_per_100,
           100000.0 * total_deaths / NULLIF(population, 0) AS deaths_per_100k
    FROM #Cases
    WHERE report_date = @as_of AND population > 0
)
SELECT location, continent, report_date, population, total_cases, total_deaths,
       ROUND(cases_per_100, 2) AS cases_per_100,
       ROUND(deaths_per_100k, 2) AS deaths_per_100k,
       CASE WHEN total_cases IS NOT NULL THEN RANK() OVER (ORDER BY cases_per_100 DESC) END AS case_rate_rank,
       CASE WHEN total_deaths IS NOT NULL THEN RANK() OVER (ORDER BY total_deaths DESC) END AS death_count_rank,
       CASE WHEN total_deaths IS NOT NULL THEN RANK() OVER (ORDER BY deaths_per_100k DESC) END AS death_rate_rank
FROM snapshot_metrics
ORDER BY deaths_per_100k DESC, location;

-- 4. How many deaths did each continent report on the same cumulative basis?
-- Count contributors to expose incomplete snapshots.
SELECT continent, @as_of AS as_of_date, COUNT(DISTINCT location) AS locations_in_extract,
       COUNT(CASE WHEN report_date = @as_of THEN total_deaths END) AS locations_reporting_deaths,
       SUM(CASE WHEN report_date = @as_of THEN total_deaths END) AS cumulative_deaths
FROM #Cases
GROUP BY continent
ORDER BY cumulative_deaths DESC;

-- 5. What were the daily and full-period global totals?
-- Sum daily changes once. Retain negative revisions. The last row spans the extract.
SELECT report_date, GROUPING(report_date) AS is_period_total,
       SUM(new_cases) AS reported_cases, SUM(new_deaths) AS reported_deaths,
       ROUND(100.0 * SUM(new_deaths) / NULLIF(SUM(new_cases), 0), 2) AS deaths_per_100_reported_cases
FROM #Cases
GROUP BY GROUPING SETS ((report_date), ())
ORDER BY GROUPING(report_date), report_date;

-- 6. How many doses were reported per 100 residents over time?
-- Keep days without vaccine reports. Missing observations may understate totals.
WITH rollout AS (
    SELECT c.continent, c.location, c.report_date, c.population, d.new_doses,
           SUM(d.new_doses) OVER (
               PARTITION BY c.location ORDER BY c.report_date
               ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
           ) AS cumulative_reported_doses
    FROM #Cases AS c
    LEFT JOIN #Doses AS d
      ON d.location = c.location AND d.report_date = c.report_date
)
SELECT *, ROUND(100.0 * cumulative_reported_doses / NULLIF(population, 0), 2) AS doses_per_100
FROM rollout
ORDER BY location, report_date;
GO

-- Optional BI view. Run after key validation. Requires view permissions.
CREATE OR ALTER VIEW dbo.vw_CovidDoseTrends AS
WITH rollout AS (
    SELECT c.continent, c.location, CAST(c.[date] AS date) AS report_date,
           CAST(c.population AS bigint) AS population,
           CAST(d.new_vaccinations AS bigint) AS new_doses,
           SUM(CAST(d.new_vaccinations AS bigint)) OVER (
               PARTITION BY c.location ORDER BY CAST(c.[date] AS date)
               ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
           ) AS cumulative_reported_doses
    FROM dbo.CovidDeaths AS c
    LEFT JOIN dbo.CovidVaccinations AS d
      ON d.location = c.location AND CAST(d.[date] AS date) = CAST(c.[date] AS date)
    WHERE c.continent IS NOT NULL AND c.continent <> ''
)
SELECT *, ROUND(100.0 * cumulative_reported_doses / NULLIF(population, 0), 2) AS doses_per_100
FROM rollout;
GO
