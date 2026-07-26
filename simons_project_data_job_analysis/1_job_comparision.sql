WITH job_base AS (
    SELECT
        job_id,
        job_title_short,
        salary_year_avg,
        job_work_from_home,
        company_id
    FROM job_postings_fact
    WHERE salary_year_avg IS NOT NULL
),

job_metrics AS (
    SELECT
        job_title_short,
        COUNT(*) AS job_count,
        ROUND(AVG(salary_year_avg), 0) AS avg_salary,
        PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY salary_year_avg) AS median_salary,
        ROUND(
            COUNT(*) FILTER (WHERE job_work_from_home = TRUE) * 100.0 / COUNT(*),
            2
        ) AS remote_ratio,
        COUNT(DISTINCT company_id) AS company_count
    FROM job_base
    GROUP BY job_title_short
),

skill_counts AS (
    SELECT
        jb.job_title_short,
        sd.skills,
        COUNT(*) AS skill_count
    FROM job_base jb
    INNER JOIN skills_job_dim sj
        ON jb.job_id = sj.job_id
    INNER JOIN skills_dim sd
        ON sj.skill_id = sd.skill_id
    GROUP BY
        jb.job_title_short,
        sd.skills
),

ranked_skills AS (
    SELECT
        job_title_short,
        skills,
        skill_count,
        ROW_NUMBER() OVER (
            PARTITION BY job_title_short
            ORDER BY skill_count DESC
        ) AS skill_rank
    FROM skill_counts
),

top_3_skills AS (
    SELECT
        job_title_short,
        STRING_AGG(
            skills || ' (' || skill_count || ')',
            ', '
            ORDER BY skill_count DESC
        ) AS top_3_skills
    FROM ranked_skills
    WHERE skill_rank <= 3
    GROUP BY job_title_short
)


SELECT
    jm.job_title_short,
    jm.job_count,
    jm.avg_salary,
    jm.median_salary,
    jm.remote_ratio,
    jm.company_count,
    ts.top_3_skills
FROM job_metrics jm
LEFT JOIN top_3_skills ts
    ON jm.job_title_short = ts.job_title_short
ORDER BY jm.avg_salary DESC;
