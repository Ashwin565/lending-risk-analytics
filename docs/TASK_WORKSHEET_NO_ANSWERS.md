# Project 2 Task Worksheet: what to do (no answers)

This is your to-do list for the lending risk project. It tells you **what to find out**, not how or what the answer is. For background, definitions and syntax lists, use `PROJECT_GUIDE.md` alongside this file.

**Rules**
1. Write every query and every line of code yourself. Search the web for syntax, not for the whole solution.
2. After each task, write 2-3 lines in your notebook or SQL file comment: *what you did, what you found, what surprised you.*
3. Every number that goes in your README or resume must come from your own run.
4. Commit to GitHub after every task, with a clear message.
5. If you can't explain a number to someone else, you aren't done with that task.

**Tick-box format:** `[ ]` = not done. Each task has **Do**, **Hints** and **Check yourself**.

---

## WEEK 0: Setup (1-2 days)
- [ ] **S1. Repo.** Create a public GitHub repo `lending-risk-analytics` with the folder structure in the guide (section 4). Add a `.gitignore` and `requirements.txt`.
- [ ] **S2. Environment.** Create a virtual environment and install pandas, numpy, matplotlib, seaborn, jupyter, sqlalchemy, pymysql (or mysql-connector).
- [ ] **S3. Data.** Run the generator script with the seed given in the guide. Put the four CSVs in `data/raw/`.
- [ ] **S4. Glossary.** Write each glossary term in the guide in your own words in `docs/glossary.md`. **Hint:** don't copy. If you can't say it simply, look it up again.
- [ ] **S5. Data dictionary.** For each table, write what one row represents and what the primary key is.

**Check yourself:** can you explain, without looking, what one row in each of the four tables means?

---

## WEEK 1: Understand, validate, load

### Pandas
- [ ] **P1. First look.** For each table: shape, data types, missing values per column, a sample of rows. Write down which columns have missing values and *why that is expected or not* (think about NTC customers, rejected applications, unpaid EMIs).
- [ ] **P2. Types.** Make sure date columns are real dates and ID columns are the right type. **Hint:** check the `parse_dates` option when reading.
- [ ] **P3. Duplicates and keys.** Prove (or disprove) that each ID column is unique. **Hint:** compare count of rows with count of unique IDs.
- [ ] **P4. Referential integrity.** Does every loan's customer exist? Does every instalment's loan exist? Does every approved application have a loan, and every rejected one none? **Hint:** use `merge` with the `indicator` option.
- [ ] **P5. Logical checks.** Find out whether any of these happen: due date before disbursal date, paid amount larger than due amount, negative amounts, `paid_date` before disbursal, closed loans with unpaid instalments, active loans with all instalments paid. Decide what to do with each case and explain.
- [ ] **P6. Summary.** Write a short "data quality report" in the notebook: what you checked, what you found, what you did.

### MySQL
- [ ] **M1. Schema.** Create the database and four tables with suitable data types, primary keys and foreign keys. **Hint:** think about which column types suit money, dates and IDs.
- [ ] **M2. Load.** Load the four CSVs. (Choose a method: import wizard, `LOAD DATA`, or `to_sql` from Pandas. Note what worked and what failed.)
- [ ] **M3. Reconcile.** Show that row counts in MySQL equal the CSV row counts for every table, and that total principal in `loans` is identical in both places.
- [ ] **M4. Indexes.** Add indexes you think will help later queries and note why.

**Check yourself:** are the Pandas and MySQL counts and totals exactly equal? If not, find out why before moving on.

---

## WEEK 2: DPD, delinquency, vintage

### Pandas
- [ ] **P7. DPD function.** Write a function that takes an instalment table and an as-of date and returns, for every instalment due by that date, its DPD. Think through the cases: paid on time or early, paid late, still unpaid, paid *after* the as-of date, not yet due. **Hint:** draw a small timeline for each case on paper first. Test it on 5 instalments by hand.
- [ ] **P8. Buckets.** Create DPD buckets: 0, 1-30, 31-60, 61-90, 90+. Count instalments and sum principal due in each.
- [ ] **P9. Loan level.** For each loan compute max DPD and the number of overdue instalments.
- [ ] **P10. Delinquency and PAR.** Compute delinquency % of due principal. Define and compute PAR 30, 60 and 90 yourself (decide the denominator and explain it).
- [ ] **P11. Segments.** Break delinquency down by credit band, product, channel, state, city tier, loan number and employment type. Write one insight per cut.
- [ ] **P12. Cohorts.** Group loans by disbursal month and build a table of delinquency % by months on book. Plot it as a heatmap.
- [ ] **P13. FPD.** Define first payment default, compute it by cohort, and compare it with later-instalment delinquency.

### MySQL (repeat the same numbers)
- [ ] **M5.** Compute the DPD bucket distribution in SQL. **Hint:** MySQL views can't use variables, so think about alternatives for the as-of date.
- [ ] **M6.** Compute delinquency % by disbursal month in SQL.
- [ ] **M7.** Compute PAR 30/60/90 in SQL.
- [ ] **M8.** **Reconcile Pandas vs SQL** for M5-M7. They must match. If they don't, explain the difference in a note (don't just adjust until they match).

**Check yourself:** does delinquency generally look worse for riskier bands? Does it look different for new vs repeat customers? If something looks odd, investigate before moving on.

---

## WEEK 3: Collections, roll rates, funnel

- [ ] **P14. Collection efficiency.** Define it clearly (collected / due, for which period, collected by when?). Compute it by due month and product. Note one way the definition could mislead.
- [ ] **P15. Collections by bucket.** How much principal was collected from instalments that were already 1-30 DPD, 31+ DPD, 90+ DPD when they were paid?
- [ ] **P16. Prepayment and penalty.** What share of instalments was paid early? How much penalty was levied vs collected, and what does the gap tell you?
- [ ] **P17. Roll-rate matrix.** Use your DPD function with two dates (one month apart). Build the matrix of bucket at the first date vs bucket at the second. Explain what each row means and which cells matter most to a collections team.
- [ ] **P18. Funnel.** From the applications table: approval rate by month, bureau-score band, income band, channel, state, new vs repeat; reject reasons; NTC approval rate. Write what a business would want to know from each.
- [ ] **M9-M10.** Re-do collection efficiency and the roll-rate matrix in SQL, and reconcile with Pandas.

**Check yourself:** can you explain the roll-rate matrix to a non-technical person in one minute?

---

## WEEK 4: Early warning, profitability, recommendations
- [ ] **P19. Early warning.** For loans, compare the share reaching 30+ DPD across groups of post-disbursal enquiries. Is there a pattern? Why can't this column be used to approve a loan?
- [ ] **P20. Income.** Define the income earned per loan (interest, processing fee, penalty: which are actually collected?). Compute by band and product.
- [ ] **P21. Principal lost.** Define it using your 90+ DPD rule, and say what is *not* captured.
- [ ] **P22. Net yield.** Define net income and net yield by band and product. Which bands and products are profitable and which aren't? Is that what you expected?
- [ ] **P23. Recommendations.** Write 2-3 concrete actions, each with the evidence (your numbers), the expected effect, and one risk or limitation.

**Check yourself:** could a manager act on each recommendation without asking you what you mean?

---

## SQL QUESTION LIST (answer all in `sql/`; each with a `-- Question:` comment)
Write the query that answers each question. The type in brackets is the skill being tested. Core = do them all. *Stretch* = optional.

**Basics and aggregation**
- [ ] Q1. List the 10 largest loans. [ORDER BY, LIMIT]
- [ ] Q2. How many distinct states and products are there? [DISTINCT, COUNT DISTINCT]
- [ ] Q3. Loans between two ticket sizes in three chosen states. [IN, BETWEEN, AND/OR]
- [ ] Q4. Total disbursal, average APR and loan count by product and band. [aggregates, GROUP BY]
- [ ] Q5. States with more than a threshold number of loans. [HAVING]
- [ ] Q6. Create ticket-size, income and bureau bands. [CASE WHEN]
- [ ] Q7. One row per band showing good vs delinquent counts side by side. [conditional aggregation]
- [ ] Q8. Customers with no bureau score; EMIs with no paid date. [NULL handling, COALESCE]
- [ ] Q9. Format state names and mask customer IDs. [string functions]
- [ ] Q10. Months on book and cohort month for each loan. [date functions]

**Joins**
- [ ] Q11. Instalments with their loan and customer details. [INNER JOIN]
- [ ] Q12. Applications with their loan, keeping rejected ones. [LEFT JOIN]
- [ ] Q13. Customers who applied but were never approved. [anti-join]
- [ ] Q14. Every product x band combination, including ones with no loans. [CROSS JOIN]
- [ ] Q15. A customer's first loan next to their second loan. [SELF JOIN]
- [ ] Q16. Combine two summaries into one result. [UNION / UNION ALL]
- [ ] *Stretch.* Q17. The same as Q12 written as a RIGHT JOIN. Q18. A full outer join using UNION. Q19. Customers with both product types using INTERSECT (check your MySQL version).

**Subqueries and CTEs**
- [ ] Q20. Loans larger than the average loan. [scalar subquery]
- [ ] Q21. Loans of customers who ever went past 90 DPD. [IN subquery]
- [ ] Q22. Customers with no delinquent loan. [NOT EXISTS]
- [ ] Q23. Each loan's principal compared with its band's average. [correlated subquery]
- [ ] Q24. Loan-level maximum DPD, then grouped by band. [derived table]
- [ ] Q25. DPD base -> bucket -> summary in a chain. [chained CTEs]
- [ ] *Stretch.* Q26. Generate a calendar of months and join disbursals so empty months show up. [recursive CTE]

**Window functions**
- [ ] Q27. Latest loan per customer. [ROW_NUMBER]
- [ ] Q28. States ranked by delinquency %. [RANK / DENSE_RANK]
- [ ] Q29. Loans split into 5 equal groups by principal, delinquency % in each. [NTILE]
- [ ] Q30. Month-over-month change in disbursal and delinquency; days between a customer's loans. [LAG / LEAD]
- [ ] Q31. A customer's first and latest loan amount. [FIRST_VALUE / LAST_VALUE]
- [ ] Q32. Cumulative disbursal and a 3-month moving delinquency. [running total, ROWS BETWEEN]
- [ ] Q33. Median income by band. [percentile via windows]

**Business metrics and objects**
- [ ] Q34. Roll-rate query with two dates. [CTE + join]
- [ ] Q35. Outstanding principal (POS) as of a date you choose. [date logic]
- [ ] Q36. Create a view that other queries reuse (think about the as-of date issue). [VIEW]
- [ ] Q37. Build a summary table with INSERT ... SELECT; test a transaction with rollback. [DML]
- [ ] Q38. Show a slow query, add an index, and compare using EXPLAIN. [performance]
- [ ] *Stretch.* Q39. A stored procedure that takes an as-of date and returns a portfolio summary. Q40. `WITH ROLLUP` subtotals. Q41. `TIMESTAMPDIFF` for MOB.

**Check yourself:** Core questions Q1-Q16 and Q20-Q25, Q27-Q38 are required (about 30). Mark which ones you found hard.

---

## PANDAS SYNTAX CHECKLIST (use each at least once in your notebooks; note where)
- [ ] Reading: `read_csv` with `parse_dates`, `dtype`, `usecols`
- [ ] Inspecting: `head`, `info`, `describe`, `value_counts`, `nunique`, `isnull`, `duplicated`
- [ ] Selecting: `loc`, `iloc`, boolean masks, `isin`, `between`, `query`
- [ ] Cleaning: `fillna`, `dropna`, `drop_duplicates`, `astype`, `rename`, `replace`, `to_datetime`, `clip`
- [ ] Strings: `.str.strip`, `.str.lower`, `.str.replace`, `.str.contains`
- [ ] New columns: `assign`, `np.where`, `np.select`, `pd.cut`, `pd.qcut`, `map`, `apply`
- [ ] Dates: `.dt` accessor, `to_period`, date subtraction
- [ ] Combining: `merge` (inner/left, `indicator`, `validate`), `concat`
- [ ] Aggregating: `groupby` with named `agg`, `transform`, `pivot_table`, `crosstab`
- [ ] Sorting: `sort_values`, `rank`, `nlargest`
- [ ] Time series: `shift`, `diff`, `pct_change`, `rolling`, `cumsum`, `resample`
- [ ] Reshaping: `pivot`, `melt`, `stack/unstack`, `set_index/reset_index`
- [ ] Stats: `quantile`, `corr`, IQR or z-score
- [ ] Pipeline style: a reusable function, `pipe` or method chaining
- [ ] Database: `to_sql`, `read_sql`
- [ ] Plotting: `df.plot`, a Seaborn heatmap

---

## WEEK 5: Dashboard, README, publishing

### Power BI
- [ ] **D1.** Load your processed tables (CSV or MySQL).
- [ ] **D2.** Write your own DAX measures: Delinquency %, PAR 90, Collection Efficiency, Approval Rate, POS, Net Yield.
- [ ] **D3.** Build the 4 pages from the guide (section 8). Every visual needs a title. Every page needs a one-line takeaway.
- [ ] **D4.** Add slicers (month, product, band, state, new/repeat) and check each one changes the visuals correctly.
- [ ] **D5.** Publish to the web (or Tableau Public) and put the link in the README. Test it in a private window.

### README
- [ ] **R1.** Write the README using the 12 sections in the guide. Findings must have your own numbers.
- [ ] **R2.** State clearly that the data is synthetic and list the simplifications.
- [ ] **R3.** Ask a friend to read it for 60 seconds and tell you what the project is about. Fix what they didn't get.

### Publish
- [ ] **L1.** Clean the repo: no stray files, clear commit history, pinned on your profile.
- [ ] **L2.** Write the LinkedIn post (150-200 words, one chart, three findings, repo and dashboard links).
- [ ] **L3.** Update your resume bullets with your real numbers. Remove placeholders.

---

## FINAL SELF-TEST (answer aloud, without notes)
1. What is DPD, and how did you compute it for an instalment paid after the as-of date?
2. What is the difference between delinquency %, PAR 90 and an NPA-style flag?
3. Explain your vintage heatmap. What does one cell mean?
4. What is FPD, and how did you define it?
5. How is collection efficiency calculated? When could it mislead?
6. Walk through your roll-rate matrix. Which cell would worry a collections head most?
7. Why can't you use the post-disbursal enquiry column to approve a loan?
8. Explain your most complex SQL query line by line.
9. Which numbers did Pandas and SQL disagree on first, and why?
10. What would you do next with more time or real data?

If any answer is shaky, go back to that task and redo it.
