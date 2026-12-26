-- Project: Digital Lending Portfolio Risk & Collections Analytics
-- Task: M4 - Indexing and Query Performance Optimization
-- Author: Ashwin V

USE lending_risk_analytics;

-- Inspect existing indexes

SHOW INDEX FROM customers;

SHOW INDEX FROM applications;

SHOW INDEX FROM loans;

SHOW INDEX FROM installments;

-- Baseline query performance before adding indexes

EXPLAIN
SELECT *
FROM installments
WHERE due_date <= '2026-11-30'
    AND paid_date IS NULL;

-- Create single-column indexes

-- Customers table
CREATE INDEX idx_customers_bureau_score
ON customers (bureau_score);

CREATE INDEX idx_customers_state
ON customers (state);

-- Applications table
CREATE INDEX idx_applications_date
ON applications (application_date);

-- Loans table
CREATE INDEX idx_loans_disbursed_date
ON loans (disbursed_date);

-- Installments table
CREATE INDEX idx_installments_due_date
ON installments (due_date);

CREATE INDEX idx_installments_paid_date
ON installments (paid_date);

-- Verify single-column indexes

SHOW INDEX FROM customers;

SHOW INDEX FROM applications;

SHOW INDEX FROM loans;

SHOW INDEX FROM installments;

EXPLAIN
SELECT *
FROM installments
WHERE due_date <= '2026-11-30'
    AND paid_date IS NULL;

-- Create composite indexes

-- 1. Overdue installment analysis

CREATE INDEX idx_installments_paid_due
ON installments (paid_date, due_date);

-- 2. Loan-level installment analysis

CREATE INDEX idx_installments_loan_due
ON installments (loan_id, due_date);

-- 3. Application approval trend analysis

CREATE INDEX idx_applications_decision_date
ON applications (decision, application_date);

-- 4. Portfolio segmentation analysis

CREATE INDEX idx_loans_product_band
ON loans (product, credit_band);

-- 5. Repeat borrower analysis

CREATE INDEX idx_loans_customer_number
ON loans (customer_id, loan_number);

-- Verify composite indexes

SHOW INDEX FROM installments;

SHOW INDEX FROM applications;

SHOW INDEX FROM loans;

EXPLAIN
SELECT *
FROM installments
WHERE due_date <= '2026-11-30'
    AND paid_date IS NULL;

-- Update table statistics after creating indexes

ANALYZE TABLE customers;
ANALYZE TABLE applications;
ANALYZE TABLE loans;
ANALYZE TABLE installments;

-- Question: Has indexing improved overdue
-- installment query performance?

EXPLAIN
SELECT *
FROM installments
WHERE due_date <= '2026-11-30'
    AND paid_date IS NULL;

EXPLAIN ANALYZE
SELECT *
FROM installments
WHERE due_date <= '2026-11-30'
    AND paid_date IS NULL;

-- ============================================
-- Index Performance Analysis Summary
-- ============================================

-- Query: Identify unpaid installments due
-- as of 2026-11-30.

-- Without indexing (simulated using USE INDEX ()):
-- Access type: ALL
-- Index used: None
-- Estimated rows: 34767
-- Execution time: 13.9 ms
-- Actual matching rows: 1095

-- With indexing:
-- Access type: ref
-- Index used: idx_installments_paid_date
-- Estimated rows: 5242
-- Execution time: 12.2 ms
-- Actual matching rows: 1095

-- Estimated row reduction: 84.92%
-- Observed execution time reduction: 12.23%

-- Conclusion:
-- Indexing changed the execution plan from a
-- full table scan to an index-based lookup.

-- Estimated rows examined decreased by 84.92%.
-- Observed execution time decreased by 12.23%.
-- Both queries returned the same 1095 records,
-- confirming consistent query results.

-- Limitations:
-- The non-indexed baseline was simulated.
-- Execution timings are based on individual runs
-- and may vary due to caching and system load.