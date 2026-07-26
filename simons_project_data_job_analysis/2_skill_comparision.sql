WITH job_base AS (
    SELECT
        job_id,
        job_title_short,
        salary_year_avg
    FROM job_postings_fact
    WHERE salary_year_avg IS NOT NULL
),

job_totals AS (
    SELECT
        job_title_short,
        COUNT(DISTINCT job_id) AS total_jobs
    FROM job_base
    GROUP BY job_title_short
),

skill_base AS (
    SELECT
        sd.skill_id,
        sd.skills,
        jb.job_id,
        jb.job_title_short,
        jb.salary_year_avg
    FROM job_base jb
    INNER JOIN skills_job_dim sj
        ON jb.job_id = sj.job_id
    INNER JOIN skills_dim sd
        ON sj.skill_id = sd.skill_id
),

skill_summary AS (
    SELECT
        skill_id,
        skills,
        COUNT(DISTINCT job_id) AS total_requested_jobs,
        ROUND(AVG(salary_year_avg), 0) AS avg_salary
    FROM skill_base
    WHERE salary_year_avg IS NOT NULL
    GROUP BY
        skill_id,
        skills
),

skill_job_counts AS (
    SELECT
        skill_id,
        skills,
        job_title_short,
        COUNT(DISTINCT job_id) AS requested_jobs_by_job
    FROM skill_base
    GROUP BY
        skill_id,
        skills,
        job_title_short
)

SELECT
    sjc.skill_id,
    sjc.skills,
    COUNT(DISTINCT sjc.job_title_short) AS job_type_coverage,
    ss.total_requested_jobs,
    ss.avg_salary,



    MAX(
        CASE
            WHEN sjc.job_title_short = 'Data Analyst'
            THEN sjc.requested_jobs_by_job
        END
    ) AS data_analyst_requested_jobs,

    MAX(
        CASE
            WHEN sjc.job_title_short = 'Data Scientist'
            THEN sjc.requested_jobs_by_job
        END
    ) AS data_scientist_requested_jobs,

    MAX(
        CASE
            WHEN sjc.job_title_short = 'Data Engineer'
            THEN sjc.requested_jobs_by_job
        END
    ) AS data_engineer_requested_jobs,

    ROUND(
        MAX(
            CASE
                WHEN sjc.job_title_short = 'Data Analyst'
                THEN sjc.requested_jobs_by_job
            END
        ) * 100.0
        / MAX(
            CASE
                WHEN jt.job_title_short = 'Data Analyst'
                THEN jt.total_jobs
            END
        ),
        2
    ) AS data_analyst_request_rate,

    ROUND(
        MAX(
            CASE
                WHEN sjc.job_title_short = 'Data Scientist'
                THEN sjc.requested_jobs_by_job
            END
        ) * 100.0
        / MAX(
            CASE
                WHEN jt.job_title_short = 'Data Scientist'
                THEN jt.total_jobs
            END
        ),
        2
    ) AS data_scientist_request_rate,

    ROUND(
        MAX(
            CASE
                WHEN sjc.job_title_short = 'Data Engineer'
                THEN sjc.requested_jobs_by_job
            END
        ) * 100.0
        / MAX(
            CASE
                WHEN jt.job_title_short = 'Data Engineer'
                THEN jt.total_jobs
            END
        ),
        2
    ) AS data_engineer_request_rate

FROM skill_job_counts sjc
INNER JOIN skill_summary ss
    ON sjc.skill_id = ss.skill_id
INNER JOIN job_totals jt
    ON sjc.job_title_short = jt.job_title_short
WHERE  ss.total_requested_jobs > 1000
GROUP BY
    sjc.skill_id,
    sjc.skills,
    ss.total_requested_jobs,
    ss.avg_salary
ORDER BY
    job_type_coverage DESC,
    ss.total_requested_jobs DESC,
    ss.avg_salary DESC;
