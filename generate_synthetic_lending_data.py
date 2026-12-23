"""
Synthetic Indian digital-lending dataset generator (for learning / portfolio use).

ALL DATA IS SYNTHETIC. It is generated with random numbers and simple risk rules.
It contains no real customers and is not taken from any real lender.

Usage:
    python generate_synthetic_lending_data.py <output_folder> [seed]

Creates 4 CSV files:
    customers.csv     one row per customer (demographics + bureau attributes)
    applications.csv  loan applications with approve / reject decision
    loans.csv         one row per disbursed loan
    installments.csv  one row per EMI (due date, paid date, amounts)

The "snapshot date" (as-of date) is fixed below. All DPD / delinquency metrics
are computed as of that date (or as of any earlier date you choose, which lets
you build roll-rate matrices and vintage curves).
"""
import os
import sys

import numpy as np
import pandas as pd

SNAPSHOT = pd.Timestamp("2026-11-30")
N_CUSTOMERS = 12000


def sigmoid(x):
    return 1.0 / (1.0 + np.exp(-x))


def main(out_dir, seed=42):
    rng = np.random.default_rng(seed)
    os.makedirs(out_dir, exist_ok=True)
    n = N_CUSTOMERS

    # ------------------------------------------------------------------ customers
    states = ["Karnataka", "Maharashtra", "Tamil Nadu", "Telangana", "Delhi", "Uttar Pradesh",
              "Gujarat", "West Bengal", "Rajasthan", "Kerala", "Bihar", "Madhya Pradesh"]
    sp = np.array([14, 15, 11, 8, 8, 10, 7, 6, 5, 5, 5, 6], dtype=float)
    sp /= sp.sum()

    ntc = rng.random(n) < 0.08                       # new-to-credit (no bureau history)
    score = np.clip(rng.normal(715, 65, n), 300, 900).round()
    util = np.clip(rng.normal(45, 22, n), 0, 100).round(1)
    customers = pd.DataFrame({
        "customer_id": np.arange(1, n + 1),
        "age": np.clip(rng.normal(31, 7, n), 21, 58).astype(int),
        "gender": rng.choice(["M", "F"], n, p=[0.68, 0.32]),
        "state": rng.choice(states, n, p=sp),
        "city_tier": rng.choice(["Tier 1", "Tier 2", "Tier 3"], n, p=[0.35, 0.40, 0.25]),
        "employment_type": rng.choice(["Salaried", "Self-employed", "Other"], n, p=[0.58, 0.30, 0.12]),
        "monthly_income": np.clip(np.exp(rng.normal(10.2, 0.5, n)), 10000, 250000).round(-2),
        "bureau_score": np.where(ntc, np.nan, score),
        "enquiries_6m": rng.poisson(np.where(ntc, 1.0, 2.5)),
        "active_tradelines": np.where(ntc, 0, rng.poisson(3.5, n)),
        "credit_utilisation_pct": np.where(ntc, np.nan, util),
        "source_channel": rng.choice(["Organic", "Partner", "Paid Marketing", "Referral"], n,
                                     p=[0.35, 0.25, 0.28, 0.12]),
    })

    s_eff = customers["bureau_score"].fillna(660).to_numpy()
    util_eff = customers["credit_utilisation_pct"].fillna(50).to_numpy()
    chan_eff = customers["source_channel"].map(
        {"Organic": 0.0, "Partner": 0.10, "Paid Marketing": 0.25, "Referral": -0.15}).to_numpy()
    emp_eff = customers["employment_type"].map({"Salaried": 0.0, "Self-employed": 0.10, "Other": 0.25}).to_numpy()
    income = customers["monthly_income"].to_numpy()
    enq = customers["enquiries_6m"].to_numpy()

    # customer-level latent risk (higher = riskier)
    z = (0.018 * (700 - s_eff)
         + 0.25 * (util_eff - 45) / 22
         + 0.15 * (enq - 2.5)
         - 0.35 * np.log(income / 27000)
         + chan_eff + emp_eff
         + rng.normal(0, 0.6, n))

    # ---------------------------------------------------------------- applications
    app_rows = []
    start = pd.Timestamp("2024-01-01")
    span_days = (pd.Timestamp("2026-10-31") - start).days
    for i in range(n):
        n_apps = rng.choice([1, 2, 3, 4, 5], p=[0.45, 0.25, 0.14, 0.09, 0.07])
        d = start + pd.Timedelta(days=int(span_days * rng.beta(1.3, 1.0)))
        for _ in range(n_apps):
            if d > SNAPSHOT:
                break
            p_app = sigmoid(0.03 * (s_eff[i] - 715) + 0.6 * np.log(income[i] / 25000) - 0.4)
            if s_eff[i] < 600:
                p_app *= 0.15
            approved = rng.random() < p_app
            if approved:
                reason = None
            elif rng.random() < 0.03:
                reason = "KYC failure"
            elif s_eff[i] < 600:
                reason = "Low bureau score"
            elif income[i] < 15000:
                reason = "Low income"
            elif enq[i] >= 6:
                reason = "High enquiries"
            else:
                reason = "Policy / other"
            app_rows.append((i + 1, d, "Approved" if approved else "Rejected", reason))
            d = d + pd.Timedelta(days=int(rng.integers(20, 150)))
    apps = pd.DataFrame(app_rows, columns=["customer_id", "application_date", "decision", "reject_reason"])
    apps = apps.sort_values(["application_date", "customer_id"]).reset_index(drop=True)
    apps.insert(0, "application_id", np.arange(1, len(apps) + 1))
    apps["bureau_score"] = customers["bureau_score"].to_numpy()[apps["customer_id"].to_numpy() - 1]
    apps["requested_amount"] = (income[apps["customer_id"].to_numpy() - 1]
                                * rng.uniform(0.3, 3.0, len(apps))).clip(3000, 200000).round(-3)

    # ---------------------------------------------------------------------- loans
    approved = apps[apps["decision"] == "Approved"].copy()
    approved = approved.sort_values(["customer_id", "application_date"])
    approved["loan_number"] = approved.groupby("customer_id").cumcount() + 1

    loan_rows, inst_rows = [], []
    loan_id = 0
    for r in approved.itertuples(index=False):
        ci = r.customer_id - 1
        disb = r.application_date + pd.Timedelta(days=int(rng.integers(0, 3)))
        if disb > SNAPSHOT:
            continue
        loan_id += 1
        inc = income[ci]
        sc = s_eff[ci]

        p_pl = np.clip((inc - 20000) / 60000, 0.05, 0.70)
        if rng.random() < p_pl:
            product = "Personal Loan"
            tenure = int(rng.choice([6, 9, 12]))
            principal = float(np.clip(inc * rng.uniform(1.0, 3.5), 20000, 200000).round(-3))
            apr = float(rng.uniform(22, 36))
        else:
            product = "Short Term Loan"
            tenure = int(rng.choice([1, 2, 3]))
            principal = float(np.clip(inc * rng.uniform(0.15, 0.6), 3000, 30000).round(-2))
            apr = float(rng.uniform(30, 48))

        band = "A" if sc >= 760 else "B" if sc >= 720 else "C" if sc >= 680 else "D" if sc >= 640 else "E"
        fee = round(principal * rng.uniform(0.02, 0.04))

        # loan-level default probability (repeat borrowers are safer)
        pd_loan = float(sigmoid(-2.45 + z[ci] - (0.4 if r.loan_number >= 2 else 0.0)))
        bad = rng.random() < pd_loan
        if bad:
            k0 = 1 if (tenure == 1 or rng.random() < 0.35) else int(rng.integers(2, tenure + 1))
        else:
            k0 = tenure + 1
        post_enq = int(rng.poisson(2.0 if bad else 0.5))   # early-warning signal

        rate_m = apr / 1200.0
        emi = principal * rate_m * (1 + rate_m) ** tenure / ((1 + rate_m) ** tenure - 1)
        bal = principal
        for k in range(1, tenure + 1):
            interest = bal * rate_m
            princ = emi - interest
            bal -= princ
            due = disb + pd.DateOffset(months=k)

            if k >= k0:                                   # stopped paying
                delay = int(rng.integers(45, 200)) if rng.random() < 0.28 else None
            else:
                u = rng.random()
                p_vlate = 0.03 + 0.20 * pd_loan
                p_late = 0.18 + 0.50 * pd_loan
                if u < p_vlate:
                    delay = int(rng.integers(31, 76))
                elif u < p_vlate + p_late:
                    delay = int(rng.integers(1, 31))
                else:
                    delay = -int(rng.integers(0, 6))      # on time or slightly early

            paid_date = None
            if delay is not None:
                pdte = due + pd.Timedelta(days=delay)
                if pdte <= SNAPSHOT:
                    paid_date = pdte
            if paid_date is not None:
                dpd_now = max(delay, 0)
            else:
                dpd_now = max((SNAPSHOT - due).days, 0)
            penalty = round(emi * 0.002 * min(dpd_now, 180)) if due <= SNAPSHOT else 0
            inst_rows.append((loan_id, k, due, round(princ, 2), round(interest, 2),
                              paid_date,
                              round(princ, 2) if paid_date is not None else 0.0,
                              round(interest, 2) if paid_date is not None else 0.0,
                              penalty, penalty if paid_date is not None else 0))
        loan_rows.append((loan_id, r.customer_id, r.application_id, product, band, int(r.loan_number),
                          principal, tenure, round(apr, 2), fee, disb, post_enq))

    loans = pd.DataFrame(loan_rows, columns=[
        "loan_id", "customer_id", "application_id", "product", "credit_band", "loan_number",
        "principal", "tenure_months", "interest_rate_apr", "processing_fee", "disbursed_date",
        "enquiries_30d_post_disbursal"])
    inst = pd.DataFrame(inst_rows, columns=[
        "loan_id", "installment_no", "due_date", "principal_due", "interest_due", "paid_date",
        "principal_paid", "interest_paid", "penalty_levied", "penalty_paid"])
    inst.insert(0, "installment_id", np.arange(1, len(inst) + 1))

    closed = inst.groupby("loan_id")["paid_date"].agg(lambda s: s.notna().all())
    last_paid = inst.groupby("loan_id")["paid_date"].max()
    loans["status"] = np.where(loans["loan_id"].map(closed), "Closed", "Active")
    loans["closed_date"] = loans["loan_id"].map(last_paid).where(loans["status"] == "Closed")
    loans["is_repeat"] = (loans["loan_number"] > 1).astype(int)

    apps = apps.merge(loans[["application_id", "loan_id"]], on="application_id", how="left")

    customers.to_csv(os.path.join(out_dir, "customers.csv"), index=False)
    apps.to_csv(os.path.join(out_dir, "applications.csv"), index=False)
    loans.to_csv(os.path.join(out_dir, "loans.csv"), index=False)
    inst.to_csv(os.path.join(out_dir, "installments.csv"), index=False)

    # ------------------------------------------------------- quick sanity summary
    due = inst[inst["due_date"] <= SNAPSHOT]
    unpaid_due = due[due["paid_date"].isna()]
    dpd = (SNAPSHOT - unpaid_due["due_date"]).dt.days
    print(f"customers={len(customers)} applications={len(apps)} loans={len(loans)} installments={len(inst)}")
    print(f"approval rate={ (apps['decision']=='Approved').mean():.1%}")
    print(f"due installments={len(due)}  unpaid as of snapshot={len(unpaid_due)} "
          f"({len(unpaid_due)/len(due):.1%}); 90+ DPD unpaid={(dpd > 90).sum()} ({(dpd > 90).sum()/len(due):.1%})")
    print("synthetic data written to", os.path.abspath(out_dir))


if __name__ == "__main__":
    if len(sys.argv) < 2:
        print(__doc__)
        sys.exit(1)
    main(sys.argv[1], int(sys.argv[2]) if len(sys.argv) > 2 else 42)
