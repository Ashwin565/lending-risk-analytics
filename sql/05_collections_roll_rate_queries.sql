-- =====================================================
-- Digital Lending Portfolio Risk & Collections Analytics
-- Week 3: Collections and Roll-Rate Analysis
-- Task M9: Collection Efficiency Analysis
-- Snapshot Date: 2026-11-30
-- =====================================================

USE lending_risk_analytics;

SET @snapshot_date = '2026-11-30';

SELECT
    DATABASE() AS current_database,
    @snapshot_date AS snapshot_date;

-- =====================================================
-- M9.1 Identify Eligible Installments
-- =====================================================

SELECT
    COUNT(*) AS total_installments,

    SUM(
        CASE
            WHEN due_date <= @snapshot_date
            THEN 1
            ELSE 0
        END
    ) AS due_installments,

    SUM(
        CASE
            WHEN due_date > @snapshot_date
            THEN 1
            ELSE 0
        END
    ) AS future_installments

FROM installments;

-- =====================================================
-- M9.2 Paid and Unpaid Installments
-- =====================================================

SELECT
    COUNT(*) AS total_due_installments,

    SUM(
        CASE
            WHEN paid_date IS NOT NULL
                AND paid_date <= @snapshot_date
            THEN 1
            ELSE 0
        END
    ) AS paid_installments,

    SUM(
        CASE
            WHEN paid_date IS NULL
                OR paid_date > @snapshot_date
            THEN 1
            ELSE 0
        END
    ) AS unpaid_installments

FROM installments

WHERE due_date <= @snapshot_date;

-- =====================================================
-- M9.3 Installment-Level Collection Calculation
-- =====================================================

SELECT
    installment_id,
    loan_id,
    due_date,
    paid_date,

    principal_due,
    interest_due,

    ROUND(
        principal_due + interest_due,
        2
    ) AS amount_due,

    CASE
        WHEN paid_date IS NOT NULL
            AND paid_date <= @snapshot_date
        THEN principal_paid
        ELSE 0
    END AS principal_collected,

    CASE
        WHEN paid_date IS NOT NULL
            AND paid_date <= @snapshot_date
        THEN interest_paid
        ELSE 0
    END AS interest_collected,

    CASE
        WHEN paid_date IS NOT NULL
            AND paid_date <= @snapshot_date
        THEN ROUND(
            principal_paid + interest_paid,
            2
        )
        ELSE 0
    END AS amount_collected

FROM installments

WHERE due_date <= @snapshot_date

LIMIT 10;

-- =====================================================
-- M9.4 Create Collection Base View
-- =====================================================

CREATE OR REPLACE VIEW vw_collection_base AS

SELECT
    i.installment_id,
    i.loan_id,
    i.installment_no,
    i.due_date,
    i.paid_date,

    DATE_FORMAT(
        i.due_date,
        '%Y-%m'
    ) AS due_month,

    l.customer_id,
    l.product,
    l.credit_band,

    i.principal_due,
    i.interest_due,

    CASE
        WHEN i.paid_date IS NOT NULL
            AND i.paid_date <= '2026-11-30'
        THEN 1
        ELSE 0
    END AS is_paid_as_of_snapshot,

    ROUND(
        i.principal_due + i.interest_due,
        2
    ) AS amount_due,

    CASE
        WHEN i.paid_date IS NOT NULL
            AND i.paid_date <= '2026-11-30'
        THEN i.principal_paid
        ELSE 0
    END AS principal_collected,

    CASE
        WHEN i.paid_date IS NOT NULL
            AND i.paid_date <= '2026-11-30'
        THEN i.interest_paid
        ELSE 0
    END AS interest_collected

FROM installments AS i

LEFT JOIN loans AS l
    ON i.loan_id = l.loan_id

WHERE i.due_date <= '2026-11-30';

SELECT *
FROM vw_collection_base
LIMIT 10;

SELECT COUNT(*) AS total_records
FROM vw_collection_base;

-- =====================================================
-- M9.5 Create Collection Detail View
-- =====================================================

CREATE OR REPLACE VIEW vw_collection_details AS

SELECT
    *,

    ROUND(
        principal_collected + interest_collected,
        2
    ) AS amount_collected,

    ROUND(
        amount_due
        - ROUND(
            principal_collected + interest_collected,
            2
        ),
        2
    ) AS uncollected_amount

FROM vw_collection_base;

-- Verify calculated columns

SELECT
    installment_id,
    product,
    due_month,
    amount_due,
    amount_collected,
    uncollected_amount

FROM vw_collection_details

LIMIT 10;

-- =====================================================
-- M9.6 Overall Collection Efficiency
-- =====================================================

CREATE OR REPLACE VIEW vw_collection_summary AS

SELECT
    COUNT(*) AS total_due_installments,

    SUM(
        is_paid_as_of_snapshot
    ) AS paid_installments,

    COUNT(*) - SUM(
        is_paid_as_of_snapshot
    ) AS unpaid_installments,

    ROUND(
        SUM(amount_due),
        2
    ) AS total_amount_due,

    ROUND(
        SUM(amount_collected),
        2
    ) AS total_amount_collected,

    ROUND(
        SUM(uncollected_amount),
        2
    ) AS total_uncollected_amount,

    ROUND(
        SUM(amount_collected) * 100.0
        / NULLIF(SUM(amount_due), 0),
        2
    ) AS collection_efficiency

FROM vw_collection_details;

SELECT *
FROM vw_collection_summary;

-- Collection efficiency by due month

-- =====================================================
-- M9.7 Monthly Collection Efficiency
-- =====================================================

CREATE OR REPLACE VIEW vw_monthly_collection AS

SELECT
    due_month,

    COUNT(*) AS total_installments,

    SUM(
        is_paid_as_of_snapshot
    ) AS paid_installments,

    ROUND(SUM(principal_due), 2)
        AS principal_due,

    ROUND(SUM(interest_due), 2)
        AS interest_due,

    ROUND(SUM(principal_collected), 2)
        AS principal_collected,

    ROUND(SUM(interest_collected), 2)
        AS interest_collected,

    ROUND(SUM(amount_due), 2)
        AS amount_due,

    ROUND(SUM(amount_collected), 2)
        AS amount_collected,

    ROUND(SUM(uncollected_amount), 2)
        AS uncollected_amount,

    COUNT(*) - SUM(
        is_paid_as_of_snapshot
    ) AS unpaid_installments,

    ROUND(
        SUM(amount_collected) * 100.0
        / NULLIF(SUM(amount_due), 0),
        2
    ) AS collection_efficiency,

    ROUND(
        SUM(is_paid_as_of_snapshot) * 100.0
        / NULLIF(COUNT(*), 0),
        2
    ) AS payment_rate

FROM vw_collection_details

GROUP BY due_month;

SELECT *
FROM vw_monthly_collection
ORDER BY due_month;

-- Identify highest collection efficiency month

SELECT
    due_month,
    amount_due,
    amount_collected,
    collection_efficiency

FROM vw_monthly_collection

ORDER BY
    collection_efficiency DESC,
    due_month

LIMIT 1;

-- Identify lowest collection efficiency month

SELECT
    due_month,
    amount_due,
    amount_collected,
    collection_efficiency

FROM vw_monthly_collection

ORDER BY
    collection_efficiency ASC,
    due_month

LIMIT 1;

-- Collection efficiency by loan product

-- =====================================================
-- M9.8 Product-Level Collection Efficiency
-- =====================================================

CREATE OR REPLACE VIEW vw_product_collection AS

SELECT
    product,

    COUNT(*) AS total_installments,

    SUM(
        is_paid_as_of_snapshot
    ) AS paid_installments,

    ROUND(SUM(principal_due), 2)
        AS principal_due,

    ROUND(SUM(interest_due), 2)
        AS interest_due,

    ROUND(SUM(principal_collected), 2)
        AS principal_collected,

    ROUND(SUM(interest_collected), 2)
        AS interest_collected,

    ROUND(SUM(amount_due), 2)
        AS amount_due,

    ROUND(SUM(amount_collected), 2)
        AS amount_collected,

    ROUND(SUM(uncollected_amount), 2)
        AS uncollected_amount,

    COUNT(*) - SUM(
        is_paid_as_of_snapshot
    ) AS unpaid_installments,

    ROUND(
        SUM(amount_collected) * 100.0
        / NULLIF(SUM(amount_due), 0),
        2
    ) AS collection_efficiency,

    ROUND(
        SUM(is_paid_as_of_snapshot) * 100.0
        / NULLIF(COUNT(*), 0),
        2
    ) AS payment_rate

FROM vw_collection_details

GROUP BY product;

SELECT *
FROM vw_product_collection

ORDER BY
    collection_efficiency DESC,
    product;

-- Identify products with the largest uncollected amounts
SELECT
    product,
    amount_due,
    amount_collected,
    uncollected_amount,
    collection_efficiency

FROM vw_product_collection

ORDER BY uncollected_amount DESC;

-- =====================================================
-- M9.9 Monthly Product Collection Efficiency
-- =====================================================

CREATE OR REPLACE VIEW vw_monthly_product_collection AS

SELECT
    due_month,
    product,

    COUNT(*) AS total_installments,

    SUM(
        is_paid_as_of_snapshot
    ) AS paid_installments,

    ROUND(SUM(principal_due), 2)
        AS principal_due,

    ROUND(SUM(interest_due), 2)
        AS interest_due,

    ROUND(SUM(principal_collected), 2)
        AS principal_collected,

    ROUND(SUM(interest_collected), 2)
        AS interest_collected,

    ROUND(SUM(amount_due), 2)
        AS amount_due,

    ROUND(SUM(amount_collected), 2)
        AS amount_collected,

    ROUND(SUM(uncollected_amount), 2)
        AS uncollected_amount,

    COUNT(*) - SUM(
        is_paid_as_of_snapshot
    ) AS unpaid_installments,

    ROUND(
        SUM(amount_collected) * 100.0
        / NULLIF(SUM(amount_due), 0),
        2
    ) AS collection_efficiency,

    ROUND(
        SUM(is_paid_as_of_snapshot) * 100.0
        / NULLIF(COUNT(*), 0),
        2
    ) AS payment_rate

FROM vw_collection_details

GROUP BY
    due_month,
    product;
-- Execute the view
SELECT *
FROM vw_monthly_product_collection

ORDER BY
    due_month,
    product;

-- =====================================================
-- M9.10 Collection Efficiency Using CTEs
-- =====================================================

WITH eligible_installments AS (

    SELECT
        installment_id,
        loan_id,
        due_date,
        paid_date,
        principal_due,
        interest_due,
        principal_paid,
        interest_paid

    FROM installments

    WHERE due_date <= @snapshot_date

),

collection_calculation AS (

    SELECT
        installment_id,
        loan_id,

        DATE_FORMAT(
            due_date,
            '%Y-%m'
        ) AS due_month,

        ROUND(
            principal_due + interest_due,
            2
        ) AS amount_due,

        CASE
            WHEN paid_date IS NOT NULL
                AND paid_date <= @snapshot_date
            THEN ROUND(
                principal_paid + interest_paid,
                2
            )
            ELSE 0
        END AS amount_collected

    FROM eligible_installments

),

monthly_summary AS (

    SELECT
        due_month,

        COUNT(*) AS total_installments,

        ROUND(
            SUM(amount_due),
            2
        ) AS amount_due,

        ROUND(
            SUM(amount_collected),
            2
        ) AS amount_collected,

        ROUND(
            SUM(amount_collected) * 100.0
            / NULLIF(SUM(amount_due), 0),
            2
        ) AS collection_efficiency

    FROM collection_calculation

    GROUP BY due_month

)

SELECT *
FROM monthly_summary

ORDER BY due_month;

-- =====================================================
-- M9.11 Product Collection Efficiency Ranking
-- =====================================================

SELECT
    product,
    total_installments,
    amount_due,
    amount_collected,
    uncollected_amount,
    collection_efficiency,

    DENSE_RANK() OVER (
        ORDER BY collection_efficiency DESC
    ) AS efficiency_rank,

    DENSE_RANK() OVER (
        ORDER BY uncollected_amount DESC
    ) AS uncollected_amount_rank

FROM vw_product_collection

ORDER BY
    efficiency_rank,
    product;

-- =====================================================
-- M9.12 Month-over-Month Collection Efficiency
-- =====================================================

WITH monthly_trend AS (

    SELECT
        due_month,
        amount_due,
        amount_collected,
        collection_efficiency,

        LAG(collection_efficiency) OVER (
            ORDER BY due_month
        ) AS previous_month_efficiency

    FROM vw_monthly_collection

)

SELECT
    due_month,
    amount_due,
    amount_collected,
    collection_efficiency,
    previous_month_efficiency,

    ROUND(
        collection_efficiency
        - previous_month_efficiency,
        2
    ) AS efficiency_change_pp,

    CASE
        WHEN previous_month_efficiency IS NULL
        THEN 'No Previous Month'

        WHEN collection_efficiency
            > previous_month_efficiency
        THEN 'Improved'

        WHEN collection_efficiency
            < previous_month_efficiency
        THEN 'Declined'

        ELSE 'Stable'

    END AS performance_trend

FROM monthly_trend

ORDER BY due_month;

-- =====================================================
-- M9.13 Collection Data Validation
-- =====================================================

SELECT
    COUNT(*) AS total_records,

    COUNT(DISTINCT installment_id)
        AS unique_installments,

    SUM(
        CASE
            WHEN product IS NULL
            THEN 1
            ELSE 0
        END
    ) AS missing_products,

    SUM(
        CASE
            WHEN due_date > '2026-11-30'
            THEN 1
            ELSE 0
        END
    ) AS future_installments

FROM vw_collection_details;

-- Validate monetary amounts

SELECT
    SUM(
        CASE
            WHEN amount_due < 0
            THEN 1
            ELSE 0
        END
    ) AS negative_due_amounts,

    SUM(
        CASE
            WHEN amount_collected < 0
            THEN 1
            ELSE 0
        END
    ) AS negative_collected_amounts,

    SUM(
        CASE
            WHEN ROUND(
                amount_collected - amount_due,
                2
            ) > 0.01
            THEN 1
            ELSE 0
        END
    ) AS excess_collection_records,

    ROUND(
        SUM(amount_due)
        - SUM(amount_collected)
        - SUM(uncollected_amount),
        2
    ) AS reconciliation_difference

FROM vw_collection_details;

-- Validate aggregated installment counts

SELECT
    (
        SELECT COUNT(*)
        FROM vw_collection_details
    ) AS base_count,

    (
        SELECT SUM(total_installments)
        FROM vw_monthly_collection
    ) AS monthly_count,

    (
        SELECT SUM(total_installments)
        FROM vw_product_collection
    ) AS product_count,

    (
        SELECT SUM(total_installments)
        FROM vw_monthly_product_collection
    ) AS monthly_product_count;

-- Validate collection efficiency range

SELECT
    'Overall Collection' AS validation_area,

    CASE
        WHEN collection_efficiency BETWEEN 0 AND 100
        THEN 'PASS'
        ELSE 'FAIL'
    END AS validation_status

FROM vw_collection_summary

UNION ALL

SELECT
    'Monthly Collection',

    CASE
        WHEN COUNT(*) > 0
            AND COUNT(*) = SUM(
                CASE
                    WHEN collection_efficiency
                        BETWEEN 0 AND 100
                    THEN 1
                    ELSE 0
                END
            )
        THEN 'PASS'
        ELSE 'FAIL'
    END

FROM vw_monthly_collection

UNION ALL

SELECT
    'Product Collection',

    CASE
        WHEN COUNT(*) > 0
            AND COUNT(*) = SUM(
                CASE
                    WHEN collection_efficiency
                        BETWEEN 0 AND 100
                    THEN 1
                    ELSE 0
                END
            )
        THEN 'PASS'
        ELSE 'FAIL'
    END

FROM vw_product_collection

UNION ALL

SELECT
    'Monthly Product Collection',

    CASE
        WHEN COUNT(*) > 0
            AND COUNT(*) = SUM(
                CASE
                    WHEN collection_efficiency
                        BETWEEN 0 AND 100
                    THEN 1
                    ELSE 0
                END
            )
        THEN 'PASS'
        ELSE 'FAIL'
    END

FROM vw_monthly_product_collection;

-- =====================================================
-- M9.14 Verify Created Collection Views
-- =====================================================

SHOW FULL TABLES

WHERE Table_type = 'VIEW'
    AND (
        Tables_in_lending_risk_analytics LIKE 'vw_collection%'
        OR Tables_in_lending_risk_analytics = 'vw_monthly_collection'
        OR Tables_in_lending_risk_analytics = 'vw_product_collection'
        OR Tables_in_lending_risk_analytics = 'vw_monthly_product_collection'
    );

-- =====================================================
-- M9.15 Key Observations
-- =====================================================

-- 1. Total eligible installments: [count]

-- 2. Paid installments: [count]

-- 3. Unpaid installments: [count]

-- 4. Total scheduled repayment amount: INR [amount]

-- 5. Total collected repayment amount: INR [amount]

-- 6. Total uncollected amount: INR [amount]

-- 7. Overall collection efficiency: [value]%

-- 8. Highest collection efficiency month:
--    [month] - [value]%

-- 9. Lowest collection efficiency month:
--    [month] - [value]%

-- 10. Highest collection efficiency product:
--     [product] - [value]%

-- 11. Product with highest uncollected exposure:
--     [product] - INR [amount]

-- Business Implications:

-- Collection efficiency analysis helps identify
-- repayment performance gaps across loan products
-- and installment due months.

-- Products with lower collection efficiency and
-- significant uncollected exposure may require
-- additional collection monitoring.

-- Recent due months should be interpreted carefully
-- due to shorter repayment observation periods.

-- Methodology:

-- Snapshot date: 2026-11-30.
-- Collection amounts include principal and interest.
-- Penalties and future-due installments are excluded.
-- Collection efficiency is grouped by due month.
-- Results are based on synthetic lending data.

-- =====================================================
-- End of Task M9
-- =====================================================


-- =====================================================
-- Task M10: Roll-Rate and Delinquency Transition Analysis
-- =====================================================

USE lending_risk_analytics;

SET @previous_snapshot = '2026-10-31';
SET @current_snapshot = '2026-11-30';

SELECT
    @previous_snapshot AS previous_snapshot,
    @current_snapshot AS current_snapshot,
    DATEDIFF(
        @current_snapshot,
        @previous_snapshot
    ) AS observation_days;

-- Create observation dates view

-- =====================================================
-- M10.1 Observation Dates
-- =====================================================

CREATE OR REPLACE VIEW vw_roll_observation_dates AS

SELECT CAST('2026-10-31' AS DATE) AS observation_date

UNION ALL

SELECT CAST('2026-11-30' AS DATE);

SELECT *
FROM vw_roll_observation_dates;

-- Calculate historical loan-level DPD

-- =====================================================
-- M10.2 Historical Loan-Level DPD
-- =====================================================

CREATE OR REPLACE VIEW vw_historical_loan_dpd AS

SELECT
    d.observation_date,

    l.loan_id,
    l.customer_id,
    l.product,
    l.credit_band,
    l.principal,
    l.disbursed_date,
    l.closed_date,

    COALESCE(
        MAX(
            DATEDIFF(
                d.observation_date,
                i.due_date
            )
        ),
        0
    ) AS current_dpd,

    COUNT(i.installment_id)
        AS unpaid_installments,

    ROUND(
        COALESCE(
            SUM(i.principal_due),
            0
        ),
        2
    ) AS overdue_principal

FROM vw_roll_observation_dates AS d

CROSS JOIN loans AS l

LEFT JOIN installments AS i

    ON l.loan_id = i.loan_id

    AND i.due_date <= d.observation_date

    AND (
        i.paid_date IS NULL
        OR i.paid_date > d.observation_date
    )

WHERE l.disbursed_date <= d.observation_date

GROUP BY
    d.observation_date,
    l.loan_id,
    l.customer_id,
    l.product,
    l.credit_band,
    l.principal,
    l.disbursed_date,
    l.closed_date;

SELECT *
FROM vw_historical_loan_dpd
LIMIT 10;

-- Classify historical DPD buckets

-- =====================================================
-- M10.3 Historical DPD Bucket Classification
-- =====================================================

CREATE OR REPLACE VIEW vw_historical_loan_snapshot AS

SELECT
    *,

    CASE
        WHEN closed_date IS NOT NULL
            AND closed_date <= observation_date
        THEN 1
        ELSE 0
    END AS is_closed,

    CASE
        WHEN closed_date IS NOT NULL
            AND closed_date <= observation_date
        THEN 'Closed'

        WHEN current_dpd = 0
        THEN '0 DPD'

        WHEN current_dpd BETWEEN 1 AND 30
        THEN '1-30 DPD'

        WHEN current_dpd BETWEEN 31 AND 60
        THEN '31-60 DPD'

        WHEN current_dpd BETWEEN 61 AND 90
        THEN '61-90 DPD'

        ELSE '90+ DPD'

    END AS dpd_bucket

FROM vw_historical_loan_dpd;

-- verify

SELECT
    observation_date,
    dpd_bucket,
    COUNT(*) AS loan_count

FROM vw_historical_loan_snapshot

GROUP BY
    observation_date,
    dpd_bucket

ORDER BY
    observation_date,
    FIELD(
        dpd_bucket,
        '0 DPD',
        '1-30 DPD',
        '31-60 DPD',
        '61-90 DPD',
        '90+ DPD',
        'Closed'
    );

-- =====================================================
-- M10.4 October and November Loan Snapshots
-- =====================================================

CREATE OR REPLACE VIEW vw_previous_loan_snapshot AS

SELECT *
FROM vw_historical_loan_snapshot

WHERE observation_date = '2026-10-31';


CREATE OR REPLACE VIEW vw_current_loan_snapshot AS

SELECT *
FROM vw_historical_loan_snapshot

WHERE observation_date = '2026-11-30';

-- Check snapshot counts:

SELECT
    'October 2026' AS snapshot_month,
    COUNT(*) AS total_loans

FROM vw_previous_loan_snapshot

UNION ALL

SELECT
    'November 2026',
    COUNT(*)

FROM vw_current_loan_snapshot;

-- Create loan transition base view

-- =====================================================
-- M10.5 Loan Transition Base
-- =====================================================

CREATE OR REPLACE VIEW vw_loan_roll_base AS

SELECT
    p.loan_id,
    p.customer_id,
    p.product,
    p.credit_band,
    p.principal,

    p.current_dpd AS current_dpd_previous,
    c.current_dpd AS current_dpd_current,

    p.dpd_bucket AS dpd_bucket_previous,
    c.dpd_bucket AS dpd_bucket_current,

    p.unpaid_installments
        AS unpaid_installments_previous,

    c.unpaid_installments
        AS unpaid_installments_current,

    p.overdue_principal
        AS overdue_principal_previous,

    c.overdue_principal
        AS overdue_principal_current

FROM vw_previous_loan_snapshot AS p

INNER JOIN vw_current_loan_snapshot AS c
    ON p.loan_id = c.loan_id

WHERE p.is_closed = 0;

SELECT *
FROM vw_loan_roll_base
LIMIT 10;

-- =====================================================
-- M10.6 DPD Bucket Ranking
-- =====================================================

CREATE OR REPLACE VIEW vw_loan_roll_ranked AS

SELECT
    *,

    CASE dpd_bucket_previous
        WHEN '0 DPD' THEN 0
        WHEN '1-30 DPD' THEN 1
        WHEN '31-60 DPD' THEN 2
        WHEN '61-90 DPD' THEN 3
        WHEN '90+ DPD' THEN 4
        ELSE NULL
    END AS previous_rank,

    CASE dpd_bucket_current
        WHEN '0 DPD' THEN 0
        WHEN '1-30 DPD' THEN 1
        WHEN '31-60 DPD' THEN 2
        WHEN '61-90 DPD' THEN 3
        WHEN '90+ DPD' THEN 4
        ELSE NULL
    END AS current_rank

FROM vw_loan_roll_base;

-- =====================================================
-- M10.7 Loan Transition Classification
-- =====================================================

CREATE OR REPLACE VIEW vw_loan_roll_transitions AS

SELECT
    *,

    CASE
        WHEN dpd_bucket_current = 'Closed'
        THEN 'Closed'

        WHEN previous_rank > 0
            AND current_rank = 0
        THEN 'Cured'

        WHEN current_rank < previous_rank
        THEN 'Improved'

        WHEN current_rank > previous_rank
        THEN 'Deteriorated'

        WHEN current_rank = previous_rank
        THEN 'Stable'

        ELSE 'Unknown'

    END AS transition_type

FROM vw_loan_roll_ranked;

SELECT
    loan_id,
    dpd_bucket_previous,
    dpd_bucket_current,
    transition_type

FROM vw_loan_roll_transitions

LIMIT 20;

-- Check transition distribution:
SELECT
    transition_type,
    COUNT(*) AS loan_count

FROM vw_loan_roll_transitions

GROUP BY transition_type

ORDER BY loan_count DESC;

-- Create DPD bucket reference view

-- =====================================================
-- M10.8 DPD Bucket Reference
-- =====================================================

CREATE OR REPLACE VIEW vw_roll_bucket_reference AS

SELECT 0 AS bucket_rank, '0 DPD' AS dpd_bucket

UNION ALL
SELECT 1, '1-30 DPD'

UNION ALL
SELECT 2, '31-60 DPD'

UNION ALL
SELECT 3, '61-90 DPD'

UNION ALL
SELECT 4, '90+ DPD'

UNION ALL
SELECT 5, 'Closed';

-- =====================================================
-- M10.9 Roll-Rate Count Distribution
-- =====================================================

CREATE OR REPLACE VIEW vw_roll_rate_counts AS

SELECT
    p.dpd_bucket AS dpd_bucket_previous,
    c.dpd_bucket AS dpd_bucket_current,

    p.bucket_rank AS previous_bucket_rank,
    c.bucket_rank AS current_bucket_rank,

    COUNT(t.loan_id) AS loan_count

FROM vw_roll_bucket_reference AS p

CROSS JOIN vw_roll_bucket_reference AS c

LEFT JOIN vw_loan_roll_transitions AS t

    ON p.dpd_bucket = t.dpd_bucket_previous

    AND c.dpd_bucket = t.dpd_bucket_current

WHERE p.bucket_rank < 5

GROUP BY
    p.dpd_bucket,
    c.dpd_bucket,
    p.bucket_rank,
    c.bucket_rank;

SELECT *
FROM vw_roll_rate_counts

ORDER BY
    previous_bucket_rank,
    current_bucket_rank;

-- =====================================================
-- M10.10 Roll-Rate Percentage Calculation
-- =====================================================

CREATE OR REPLACE VIEW vw_roll_rate_percentages AS

SELECT
    *,

    SUM(loan_count) OVER (
        PARTITION BY dpd_bucket_previous
    ) AS previous_bucket_total,

    ROUND(
        loan_count * 100.0
        / NULLIF(
            SUM(loan_count) OVER (
                PARTITION BY dpd_bucket_previous
            ),
            0
        ),
        2
    ) AS roll_rate_pct

FROM vw_roll_rate_counts;

SELECT
    dpd_bucket_previous,
    dpd_bucket_current,
    loan_count,
    previous_bucket_total,
    roll_rate_pct

FROM vw_roll_rate_percentages

ORDER BY
    previous_bucket_rank,
    current_bucket_rank;

-- =====================================================
-- M10.11 Roll-Rate Count Matrix
-- =====================================================

CREATE OR REPLACE VIEW vw_roll_count_matrix AS

SELECT
    dpd_bucket_previous,

    SUM(
        CASE WHEN dpd_bucket_current = '0 DPD'
        THEN loan_count ELSE 0 END
    ) AS `0 DPD`,

    SUM(
        CASE WHEN dpd_bucket_current = '1-30 DPD'
        THEN loan_count ELSE 0 END
    ) AS `1-30 DPD`,

    SUM(
        CASE WHEN dpd_bucket_current = '31-60 DPD'
        THEN loan_count ELSE 0 END
    ) AS `31-60 DPD`,

    SUM(
        CASE WHEN dpd_bucket_current = '61-90 DPD'
        THEN loan_count ELSE 0 END
    ) AS `61-90 DPD`,

    SUM(
        CASE WHEN dpd_bucket_current = '90+ DPD'
        THEN loan_count ELSE 0 END
    ) AS `90+ DPD`,

    SUM(
        CASE WHEN dpd_bucket_current = 'Closed'
        THEN loan_count ELSE 0 END
    ) AS `Closed`

FROM vw_roll_rate_counts

GROUP BY dpd_bucket_previous;

SELECT *
FROM vw_roll_count_matrix

ORDER BY FIELD(
    dpd_bucket_previous,
    '0 DPD',
    '1-30 DPD',
    '31-60 DPD',
    '61-90 DPD',
    '90+ DPD'
);

-- =====================================================
-- M10.12 Roll-Rate Percentage Matrix
-- =====================================================

CREATE OR REPLACE VIEW vw_roll_percentage_matrix AS

SELECT
    dpd_bucket_previous,

    MAX(
        CASE WHEN dpd_bucket_current = '0 DPD'
        THEN roll_rate_pct END
    ) AS `0 DPD`,

    MAX(
        CASE WHEN dpd_bucket_current = '1-30 DPD'
        THEN roll_rate_pct END
    ) AS `1-30 DPD`,

    MAX(
        CASE WHEN dpd_bucket_current = '31-60 DPD'
        THEN roll_rate_pct END
    ) AS `31-60 DPD`,

    MAX(
        CASE WHEN dpd_bucket_current = '61-90 DPD'
        THEN roll_rate_pct END
    ) AS `61-90 DPD`,

    MAX(
        CASE WHEN dpd_bucket_current = '90+ DPD'
        THEN roll_rate_pct END
    ) AS `90+ DPD`,

    MAX(
        CASE WHEN dpd_bucket_current = 'Closed'
        THEN roll_rate_pct END
    ) AS `Closed`

FROM vw_roll_rate_percentages

GROUP BY dpd_bucket_previous;

SELECT *
FROM vw_roll_percentage_matrix

ORDER BY FIELD(
    dpd_bucket_previous,
    '0 DPD',
    '1-30 DPD',
    '31-60 DPD',
    '61-90 DPD',
    '90+ DPD'
);

-- =====================================================
-- M10.13 Loan Transition Summary
-- =====================================================

CREATE OR REPLACE VIEW vw_roll_transition_summary AS

SELECT
    transition_type,

    COUNT(*) AS loan_count,

    ROUND(
        SUM(principal),
        2
    ) AS original_principal,

    ROUND(
        SUM(overdue_principal_previous),
        2
    ) AS previous_overdue_principal,

    ROUND(
        SUM(overdue_principal_current),
        2
    ) AS current_overdue_principal,

    ROUND(
        COUNT(*) * 100.0
        / NULLIF(
            SUM(COUNT(*)) OVER (),
            0
        ),
        2
    ) AS loan_share_pct

FROM vw_loan_roll_transitions

GROUP BY transition_type;

SELECT *
FROM vw_roll_transition_summary

ORDER BY loan_count DESC;

-- =====================================================
-- M10.14 Roll-Rate Metric Counts
-- =====================================================

CREATE OR REPLACE VIEW vw_roll_metric_counts AS

SELECT
    COUNT(*) AS total_roll_loans,

    SUM(
        CASE WHEN previous_rank > 0
        THEN 1 ELSE 0 END
    ) AS previous_delinquent_loans,

    SUM(
        CASE WHEN previous_rank = 0
        THEN 1 ELSE 0 END
    ) AS previous_current_loans,

    SUM(
        CASE WHEN transition_type = 'Cured'
        THEN 1 ELSE 0 END
    ) AS cured_loans,

    SUM(
        CASE WHEN transition_type = 'Improved'
        THEN 1 ELSE 0 END
    ) AS improved_loans,

    SUM(
        CASE WHEN transition_type = 'Deteriorated'
        THEN 1 ELSE 0 END
    ) AS deteriorated_loans,

    SUM(
        CASE WHEN transition_type = 'Stable'
        THEN 1 ELSE 0 END
    ) AS stable_loans,

    SUM(
        CASE WHEN transition_type = 'Closed'
        THEN 1 ELSE 0 END
    ) AS closed_loans,

    SUM(
        CASE WHEN previous_rank = 0
            AND current_rank > 0
        THEN 1 ELSE 0 END
    ) AS new_delinquent_loans

FROM vw_loan_roll_transitions;

-- =====================================================
-- M10.15 Overall Roll-Rate Performance Summary
-- =====================================================

CREATE OR REPLACE VIEW vw_roll_rate_summary AS

SELECT
    *,

    ROUND(
        cured_loans * 100.0
        / NULLIF(previous_delinquent_loans, 0),
        2
    ) AS cure_rate,

    ROUND(
        improved_loans * 100.0
        / NULLIF(previous_delinquent_loans, 0),
        2
    ) AS improvement_rate,

    ROUND(
        deteriorated_loans * 100.0
        / NULLIF(total_roll_loans, 0),
        2
    ) AS deterioration_rate,

    ROUND(
        stable_loans * 100.0
        / NULLIF(total_roll_loans, 0),
        2
    ) AS stabilization_rate,

    ROUND(
        closed_loans * 100.0
        / NULLIF(total_roll_loans, 0),
        2
    ) AS closure_rate,

    ROUND(
        new_delinquent_loans * 100.0
        / NULLIF(previous_current_loans, 0),
        2
    ) AS new_delinquency_rate

FROM vw_roll_metric_counts;

SELECT *
FROM vw_roll_rate_summary;

-- =====================================================
-- M10.16 Product-Level Roll Rates
-- =====================================================

SELECT
    product,

    COUNT(*) AS total_loans,

    SUM(
        CASE WHEN transition_type = 'Deteriorated'
        THEN 1 ELSE 0 END
    ) AS deteriorated_loans,

    SUM(
        CASE WHEN transition_type = 'Cured'
        THEN 1 ELSE 0 END
    ) AS cured_loans,

    ROUND(
        SUM(
            CASE WHEN transition_type = 'Deteriorated'
            THEN 1 ELSE 0 END
        ) * 100.0 / NULLIF(COUNT(*), 0),
        2
    ) AS deterioration_rate,

    ROUND(
        SUM(
            CASE WHEN transition_type = 'Cured'
            THEN 1 ELSE 0 END
        ) * 100.0

        / NULLIF(
            SUM(
                CASE WHEN previous_rank > 0
                THEN 1 ELSE 0 END
            ),
            0
        ),
        2
    ) AS cure_rate

FROM vw_loan_roll_transitions

GROUP BY product

ORDER BY deterioration_rate DESC;

-- =====================================================
-- M10.17 Credit Band Roll Rates
-- =====================================================

SELECT
    credit_band,

    COUNT(*) AS total_loans,

    SUM(
        CASE WHEN transition_type = 'Deteriorated'
        THEN 1 ELSE 0 END
    ) AS deteriorated_loans,

    ROUND(
        SUM(
            CASE WHEN transition_type = 'Deteriorated'
            THEN 1 ELSE 0 END
        ) * 100.0 / NULLIF(COUNT(*), 0),
        2
    ) AS deterioration_rate,

    ROUND(
        SUM(
            CASE WHEN transition_type = 'Cured'
            THEN 1 ELSE 0 END
        ) * 100.0

        / NULLIF(
            SUM(
                CASE WHEN previous_rank > 0
                THEN 1 ELSE 0 END
            ),
            0
        ),
        2
    ) AS cure_rate

FROM vw_loan_roll_transitions

GROUP BY credit_band

ORDER BY credit_band;

-- =====================================================
-- M10.18 Roll-Rate Validation
-- =====================================================

SELECT
    (
        SELECT COUNT(*)
        FROM vw_previous_loan_snapshot
        WHERE is_closed = 0
    ) AS expected_tracked_loans,

    (
        SELECT COUNT(*)
        FROM vw_loan_roll_transitions
    ) AS actual_tracked_loans,

    (
        SELECT SUM(loan_count)
        FROM vw_roll_rate_counts
    ) AS matrix_total_loans;


SELECT
    COUNT(*) AS total_records,

    COUNT(DISTINCT loan_id)
        AS unique_loans,

    SUM(
        CASE WHEN transition_type = 'Unknown'
        THEN 1 ELSE 0 END
    ) AS unknown_transitions

FROM vw_loan_roll_transitions;

SELECT
    dpd_bucket_previous,

    SUM(loan_count) AS total_loans,

    ROUND(
        SUM(roll_rate_pct),
        2
    ) AS total_percentage,

    CASE
        WHEN SUM(loan_count) = 0
        THEN 'NOT APPLICABLE'

        WHEN ABS(
            SUM(roll_rate_pct) - 100
        ) <= 0.04
        THEN 'PASS'

        ELSE 'FAIL'

    END AS validation_status

FROM vw_roll_rate_percentages

GROUP BY dpd_bucket_previous;

SELECT
    COUNT(*) AS compared_loans,

    SUM(
        CASE
            WHEN c.current_dpd = w.current_dpd
            THEN 1 ELSE 0
        END
    ) AS matched_loans,

    SUM(
        CASE
            WHEN w.loan_id IS NULL
                OR c.current_dpd <> w.current_dpd
            THEN 1 ELSE 0
        END
    ) AS mismatched_loans

FROM vw_current_loan_snapshot AS c

LEFT JOIN vw_loan_delinquency AS w
    ON c.loan_id = w.loan_id;

SELECT
    total_roll_loans,

    cured_loans
    + improved_loans
    + deteriorated_loans
    + stable_loans
    + closed_loans AS classified_loans,

    CASE
        WHEN total_roll_loans = (
            cured_loans
            + improved_loans
            + deteriorated_loans
            + stable_loans
            + closed_loans
        )
        THEN 'PASS'
        ELSE 'FAIL'
    END AS validation_status

FROM vw_roll_rate_summary;

SHOW FULL TABLES
WHERE Table_type = 'VIEW';