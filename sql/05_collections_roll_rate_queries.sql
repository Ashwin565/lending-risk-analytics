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