# COVID-19 Cases, Deaths and Vaccinations Using SQL

I used SQL Server to explore how reported COVID-19 cases and deaths changed over time, compare countries of different sizes, and track vaccine doses administered across locations.

[View the SQL analysis](covid19_analysis.sql)

## Business Problem

Imagine you're preparing a weekly briefing for a public health reporting team. One country leads the case count, but it also has a much larger population than its neighbours. Would it still lead if the team compared cases per 100 residents?

To help the team interpret the numbers, I explored five questions.

- How did reported cases and deaths change over time in the United States?
- Which countries recorded the most cases relative to their population, and on which dates?
- Which countries recorded the highest cumulative death counts? Which country-level count was highest within each continent?
- How many new cases and deaths were reported globally each day and across the full reporting period?
- How did vaccine doses accumulate over time relative to each location’s population?

## Dataset

The analysis uses two tables in the `PortfolioProject2026` database. I joined them using both `location` and `date` so that each vaccination record lines up with the population for the same place and day.

| Table | Columns | What they describe |
|---|---|---|
| Both tables | `location`, `date` | Reporting location and observation date |
| `CovidDeaths` | `continent`, `population` | Geographic grouping and population size |
| `CovidDeaths` | `new_cases`, `total_cases` | Daily and cumulative reported cases |
| `CovidDeaths` | `new_deaths`, `total_deaths` | Daily and cumulative reported deaths |
| `CovidVaccinations` | `new_vaccinations` | Vaccine doses administered each day |

The source files are a deaths CSV (85,171 rows, 26 columns) and a vaccination workbook (1,048,575 data rows, 37 columns). Both cover January 1, 2020 through April 30, 2021. The original publisher and extraction date are unconfirmed. The repository includes the original deaths CSV and a cleaned vaccination CSV. The source Excel workbook is excluded.

| Download | Rows | Columns |
|---|---:|---:|
| [CovidDeaths.csv](data/CovidDeaths.csv) | 85,171 | 26 |
| [CovidVaccinations.csv](data/CovidVaccinations.csv) | 85,171 | 5 |

The cleaned file retains location, date, total doses, people vaccinated and daily doses. After verifying that all three measures agreed across repeated rows, I retained one row per location and date. All 85,171 keys matched the deaths file one-to-one.

### Why the join needs a data quality check

The deaths file has one record per location and date. The vaccination workbook repeats each pair 12 or 13 times. I checked all 85,171 distinct pairs against the deaths file. The repeated values agreed for `new_vaccinations`, `total_vaccinations` and `people_vaccinated`.

Joining the unfiltered workbook to the 81,060 death records with a nonblank continent produces **997,632 rows**. That inflates the sum of reported daily doses from 946,855,135 to 11,652,035,278. The original SQL assumes unique inputs. The published CSV already removes these repeated pairs.

## Project Workflow

1. Inspect the records in location and date order.
2. Select the case, death and population fields needed for comparison.
3. Calculate ratios for the US time series and compare country-level observations.
4. Aggregate daily reports to produce global daily and full-period totals.
5. Join vaccination records and calculate a running total for each location.
6. Prepare a SQL view for future dashboard development.

## Exploratory Data Analysis

### How did reported cases and deaths change in the US?

I calculated two measures from cumulative reported cases. Each answers a different question.

| Measure | Calculation | How to read it |
|---|---|---|
| Reported case fatality ratio | Total deaths ÷ total cases × 100 | Reported deaths per 100 reported cases |
| Cases per 100 residents | Total cases ÷ population × 100 | Reported case volume relative to population size |

A person can have more than one reported infection. Cases per 100 residents can therefore exceed 100. The original US queries use `LIKE '%states%'`, so the matching location names should be checked before presenting the series as US-only.

### Which locations recorded the highest counts?

I sorted case figures relative to population and used `MAX()` to find the highest cumulative death counts. The grouping determines what each row represents.

| Grouping | What one result row represents |
|---|---|
| Location, date and population | Cases per 100 residents for one location on one date. A location can appear several times. |
| Location | The highest cumulative death count recorded for that location across all dates. |
| Continent | The largest individual location’s cumulative death count observed within that continent. A continent-wide total requires adding location counts for a common date. |

### How did global reporting change over time?

I summed `new_cases` and `new_deaths` by date, then repeated the calculation across the full period. Adding daily changes avoids counting earlier cases again each time they appear in a cumulative total.

For these queries, I filtered on `continent IS NOT NULL` to exclude aggregate rows where the continent field is missing. The daily death-to-case ratio compares reports received on the same day. Deaths reported that day may relate to cases recorded weeks earlier.

### How did vaccine delivery progress?

I used a window function to keep each daily observation visible while calculating the running total for its location.

```sql
SUM(CONVERT(int, vac.new_vaccinations)) OVER (
    PARTITION BY dea.location
    ORDER BY dea.location, dea.date
) AS RollingPeopleVaccinated
```

`PARTITION BY` restarts the calculation for each location. Ordering by date adds each day’s doses to the previous total. The inner join includes only dates present in both tables.

I used a common table expression (CTE) and a temporary table to reuse the running total in a second calculation. The view makes the daily figures and running total available for visualisation.

**How to interpret the result**  
The original alias `RollingPeopleVaccinated` counts doses. Someone receiving two doses contributes twice. Dividing this total by population and multiplying by 100 gives doses per 100 residents. First-dose coverage would require a count of distinct people who received at least one dose.

## Results and Business Recommendations

I independently calculated the following results from the files using decimal arithmetic. The global figures sum daily changes across 210 locations with a nonblank continent. They describe this historical extract.

| Measure | Result |
|---|---:|
| Reported new cases summed over the period | 150,574,977 |
| Reported new deaths summed over the period | 3,180,206 |
| Reported deaths per 100 reported cases | 2.11 |
| Highest recorded cumulative deaths by location | United States (576,232), Brazil (403,781), Mexico (216,907) |

**US vaccination reporting on April 30, 2021**  
The cumulative fields show 240,159,677 doses and 144,894,586 people with at least one dose. Summing the available daily dose records after deduplication gives 227,590,819 doses. The difference of 12,568,858 shows why a dashboard should reconcile its running total with the source cumulative field before publication.

### Reporting recommendations

| Output | Recommendation for the reporting team |
|---|---|
| US case and death time series | Plot both ratios separately and label each denominator so readers know which population is being compared. |
| Country and continent comparisons | Show the observation date next to each value. Use a common date for a country leaderboard and label the continent measure as a maximum. |
| Daily and full-period global totals | Use daily changes to investigate spikes and period totals to summarize overall reporting volume. |
| Cumulative vaccine doses | Track delivery in doses per 100 residents. Use a separate indicator for the share of people vaccinated. |

## Technologies and SQL Skills

- **Microsoft SQL Server and SQL Server Management Studio (SSMS)** for querying and reporting
- **T-SQL** for filtering, grouping, sorting, rounding and converting data types
- **Inner joins and window functions** for combining datasets and calculating running totals
- **CTEs, temporary tables and views** for reusing calculations and preparing dashboard data

## Repository Structure

| File | Purpose |
|---|---|
| [README.md](README.md) | Business questions, methodology and interpretation |
| [covid19_analysis.sql](covid19_analysis.sql) | Original SQL queries and vaccination view |

## How to Run the Project

1. Download [covid19_analysis.sql](covid19_analysis.sql) and open it in SSMS.
2. Download both files from [data](data/). In SQL Server, import `CovidDeaths.csv` as `dbo.CovidDeaths` and `CovidVaccinations.csv` as `dbo.CovidVaccinations` in `PortfolioProject2026`. Use the first row as headers, import dates as `date`, and preserve blank values as SQL NULL, especially in `continent`. Use decimal types for counts used in ratios. Check for 85,171 rows in each table before running the queries.
3. Select the target database. Run each query block separately, including the CTE with its following `SELECT`. Keep the temporary table statements in the same session.
4. Run the final `CREATE VIEW` statement as a separate batch if you have permission and the view does not already exist.

Before interpreting percentages, check that the inputs support decimal division and that denominators are greater than zero. The original queries can truncate fractions with integer inputs or fail on zero denominators.

## Future Improvements

- Validate location and date combinations before joining the tables and investigate missing reporting days.
- Standardize the location filters across the vaccination queries and protect percentage calculations against division by zero.
- Compare countries on the same date and calculate continent totals by summing one record per location.
- Build a Power BI dashboard with country filters, trend lines and a choice between counts and population-adjusted rates.

## Key Takeaway

The most important reporting decision in this project is choosing what to count. Daily cases can be added across dates, cumulative cases already include earlier reports, and vaccine doses can count the same person more than once. Those distinctions determine which questions a dashboard can answer.
