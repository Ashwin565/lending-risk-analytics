-- Project: Digital Lending Portfolio Risk & Collections Analytics
-- Task: M2 - Import CSV Data
-- Snapshot Date: 2026-11-30

USE lending_risk_analytics;

-- 1. Import Customers Data

LOAD DATA LOCAL INFILE
'C:/Users/Ashwin.V/git/lending-risk-analytics/data/raw/customers.csv'
INTO TABLE customers
FIELDS TERMINATED BY ','
OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS
(
    customer_id,
    age,
    gender,
    state,
    city_tier,
    employment_type,
    monthly_income,
    @bureau_score,
    enquiries_6m,
    active_tradelines,
    @credit_utilisation_pct,
    @source_channel
)
SET
    bureau_score = NULLIF(@bureau_score, ''),
    credit_utilisation_pct = NULLIF(@credit_utilisation_pct, ''),
    source_channel = TRIM(TRAILING '\r' FROM @source_channel);

-- 2. Import Applications Data

LOAD DATA LOCAL INFILE
'C:/Users/Ashwin.V/git/lending-risk-analytics/data/raw/applications.csv'
INTO TABLE applications
FIELDS TERMINATED BY ','
OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS
(
    application_id,
    customer_id,
    application_date,
    decision,
    @reject_reason,
    @bureau_score,
    requested_amount,
    @loan_id
)
SET
    reject_reason = NULLIF(@reject_reason, ''),
    bureau_score = NULLIF(@bureau_score, ''),
    loan_id = NULLIF(TRIM(TRAILING '\r' FROM @loan_id), '');

SHOW WARNINGS;

SELECT COUNT(*) AS total_applications
FROM applications;

-- 3. Import Loans Data

LOAD DATA LOCAL INFILE
'C:/Users/Ashwin.V/git/lending-risk-analytics/data/raw/loans.csv'
INTO TABLE loans
FIELDS TERMINATED BY ','
OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS
(
    loan_id,
    customer_id,
    application_id,
    product,
    credit_band,
    loan_number,
    principal,
    tenure_months,
    interest_rate_apr,
    processing_fee,
    disbursed_date,
    enquiries_30d_post_disbursal,
    status,
    @closed_date,
    @is_repeat
)
SET
    closed_date = NULLIF(@closed_date, ''),
    is_repeat = TRIM(TRAILING '\r' FROM @is_repeat);

SHOW WARNINGS;

SELECT COUNT(*) AS total_loans
FROM loans;

-- 4. Import Installments Data

LOAD DATA LOCAL INFILE
'C:/Users/Ashwin.V/git/lending-risk-analytics/data/raw/installments.csv'
INTO TABLE installments
FIELDS TERMINATED BY ','
OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS
(
    installment_id,
    loan_id,
    installment_no,
    due_date,
    principal_due,
    interest_due,
    @paid_date,
    principal_paid,
    interest_paid,
    penalty_levied,
    @penalty_paid
)
SET
    paid_date = NULLIF(@paid_date, ''),
    penalty_paid = TRIM(TRAILING '\r' FROM @penalty_paid);

SHOW WARNINGS;
SELECT COUNT(*) AS total_installments
FROM installments;

SELECT a.application_id, a.loan_id
FROM applications a
LEFT JOIN loans l
    ON a.loan_id = l.loan_id
WHERE a.loan_id IS NOT NULL
    AND l.loan_id IS NULL;

ALTER TABLE applications
ADD CONSTRAINT fk_application_loan
FOREIGN KEY (loan_id)
REFERENCES loans(loan_id);

SHOW CREATE TABLE applications;

-- 5. Verify Imported Row Counts

SELECT 'Customers' AS table_name,
       COUNT(*) AS total_rows
FROM customers

UNION ALL

SELECT 'Applications', COUNT(*)
FROM applications

UNION ALL

SELECT 'Loans', COUNT(*)
FROM loans

UNION ALL

SELECT 'Installments', COUNT(*)
FROM installments;

-- Preview imported records

SELECT * FROM customers
LIMIT 5;

SELECT * FROM applications
LIMIT 5;

SELECT * FROM loans
LIMIT 5;

SELECT * FROM installments
LIMIT 5;

-- Verify missing values

SELECT
    COUNT(*) - COUNT(bureau_score) AS missing_bureau_score,
    COUNT(*) - COUNT(credit_utilisation_pct) AS missing_utilisation
FROM customers;

SELECT
    COUNT(*) - COUNT(bureau_score) AS missing_bureau_score,
    COUNT(*) - COUNT(reject_reason) AS missing_reject_reason,
    COUNT(*) - COUNT(loan_id) AS missing_loan_id
FROM applications;

SELECT
    COUNT(*) - COUNT(closed_date) AS missing_closed_date
FROM loans;

SELECT
    COUNT(*) - COUNT(paid_date) AS missing_paid_date
FROM installments;

-- 5. Validate Record Counts

SELECT 'customers' AS table_name, COUNT(*) AS total_records
FROM customers

UNION ALL

SELECT 'applications', COUNT(*)
FROM applications

UNION ALL

SELECT 'loans', COUNT(*)
FROM loans

UNION ALL

SELECT 'installments', COUNT(*)
FROM installments;

-- 6. Validate Application-Loan Relationship

SELECT COUNT(*) AS invalid_loan_references
FROM applications AS a
LEFT JOIN loans AS l
    ON a.loan_id = l.loan_id
WHERE a.loan_id IS NOT NULL
    AND l.loan_id IS NULL;

-- 7. Add Application-Loan Foreign Key

ALTER TABLE applications
ADD CONSTRAINT fk_application_loan
FOREIGN KEY (loan_id)
REFERENCES loans(loan_id);

-- 8. Validate Missing Values

SELECT
    COUNT(*) - COUNT(bureau_score)
        AS missing_bureau_score,
    COUNT(*) - COUNT(credit_utilisation_pct)
        AS missing_credit_utilisation
FROM customers;

SELECT
    COUNT(*) - COUNT(reject_reason)
        AS missing_reject_reason,
    COUNT(*) - COUNT(bureau_score)
        AS missing_bureau_score,
    COUNT(*) - COUNT(loan_id)
        AS missing_loan_id
FROM applications;

SELECT
    COUNT(*) - COUNT(closed_date)
        AS missing_closed_date
FROM loans;

SELECT
    COUNT(*) - COUNT(paid_date)
        AS missing_paid_date
FROM installments;