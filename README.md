# COVID-19 reporting with SQL Server

**Hanieh Farshi** · Data Analytics & Business Intelligence · [Explore the SQL](covid_analysis.sql)

## Executive summary

Which countries recorded the most deaths, and which experienced the highest reported mortality relative to population? I built a SQL Server analysis that places both rankings side by side on the same date. It also tracks US case trends, summarizes global reporting and prepares a daily vaccination dataset for a BI dashboard.

## Business problem

A team reviewing regional performance needs to distinguish the scale of reported losses from their impact relative to population. A single leaderboard can obscure that difference. Vaccination reports present a similar challenge because one person can receive several doses.

## Results and interpretation

A worked example illustrates how the choice of metric changes the ranking. **These figures are synthetic.** The repository contains the analysis code without the underlying data extract or verified country results.

| Example location | Population | Reported deaths | Deaths per 100,000 | Rank by count | Rank by rate |
|---|---:|---:|---:|---:|---:|
| A | 1,000,000 | 500 | 50 | 1 | 2 |
| B | 100,000 | 100 | 100 | 2 | 1 |

A recorded five times as many deaths. B recorded twice as many deaths per 100,000 residents. A report sorted only by count would put B second and hide its higher rate.

## Analytical questions and methodology

| Question | SQL approach | Interpretation |
|---|---|---|
| How did US outcomes change over time? | Divide cumulative deaths by reported cases and cases by population. | Repeat infections can count more than once. |
| Which locations rank highest? | Use three window rankings on one reporting date. | The comparison includes locations with a positive population and a row on that date. |
| How complete are continent totals? | Sum each location once and compare contributing locations with all locations in the extract. | Missing reports can depress totals. |
| What changed globally? | Aggregate daily changes with grouping sets for daily and full-period results. | Reporting delays mean same-day deaths and cases can refer to different groups. |
| How did vaccine delivery progress? | Join on location and date, then accumulate daily doses separately for each location. | Doses per 100 can exceed 100. Missing daily reports can understate the running sum. |

## Reporting recommendations

- Show counts and rates together. Include population and reporting date in the tooltip so readers can explain ranking changes.
- Check the contributor counts before sharing a continent comparison. If the last day is incomplete, select an earlier common date and rerun the rankings.
- Use doses per 100 to track delivery volume. To measure first-dose coverage, obtain a cumulative count of distinct people vaccinated and divide by population.

## SQL skills

T-SQL · joins · common table expressions · temporary tables · unique indexes · window functions · grouping sets · reusable views

## Run the analysis

1. In SQL Server 2016 SP1 or later, import the two tables below into a development database. Use one row per location and calendar date, typed dates, whole-number counts and SQL NULL for missing values. Aggregate regions should have a blank or NULL continent.
2. Open [covid_analysis.sql](covid_analysis.sql) in SQL Server Management Studio. Change the opening database name if needed. Run sections 1–6 together. If a unique index fails, resolve duplicate keys before interpreting any results.
3. Review the date range and reporting completeness. Adjust `@as_of` for a historical comparison. The optional final batch creates or updates `dbo.vw_CovidDoseTrends` for dashboard use.

| Input table | Required columns |
|---|---|
| `dbo.CovidDeaths` | continent, location, date, population, total_cases, new_cases, total_deaths, new_deaths |
| `dbo.CovidVaccinations` | location, date, new_vaccinations |

## Next steps

Document the source and extract date, reconcile global totals against the source, then publish a dated results table and a Power BI dashboard with a count/rate toggle.
