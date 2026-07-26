WITH skill_pair_jobs AS (
    SELECT
        sj1.skill_id AS skill_id_1,
        sd1.skills AS skill_1,
        sj2.skill_id AS skill_id_2,
        sd2.skills AS skill_2,
        jp.job_id,
        jp.job_title_short,
        jp.salary_year_avg
    FROM job_postings_fact AS jp
    INNER JOIN skills_job_dim AS sj1
        ON jp.job_id = sj1.job_id
    INNER JOIN skills_job_dim AS sj2
        ON jp.job_id = sj2.job_id
        AND sj1.skill_id < sj2.skill_id
    INNER JOIN skills_dim AS sd1
        ON sj1.skill_id = sd1.skill_id
    INNER JOIN skills_dim AS sd2
        ON sj2.skill_id = sd2.skill_id
    WHERE
        jp.salary_year_avg IS NOT NULL
        AND jp.job_title_short IS NOT NULL
        AND sd1.skills <> sd2.skills
),

pair_role_stats AS (
    SELECT
        skill_id_1,
        skill_1,
        skill_id_2,
        skill_2,
        job_title_short,
        COUNT(DISTINCT job_id) AS role_job_count
    FROM skill_pair_jobs
    GROUP BY
        skill_id_1,
        skill_1,
        skill_id_2,
        skill_2,
        job_title_short
    HAVING
COUNT(DISTINCT job_id) >= 100
),
ranked_pair_roles AS (
    SELECT
        skill_id_1,
        skill_1,
        skill_id_2,
        skill_2,
        job_title_short,
        role_job_count,
        ROW_NUMBER() OVER (
            PARTITION BY skill_id_1, skill_id_2
            ORDER BY role_job_count DESC, job_title_short
        ) AS role_rank
    FROM pair_role_stats
),
eligible_pair_roles AS (
    SELECT
        skill_id_1,
        skill_1,
        skill_id_2,
        skill_2,
        COUNT(*) AS job_type_count,
        SUM(role_job_count) AS total_jobs,
        STRING_AGG(
            job_title_short || ' (' || role_job_count || ')',
            ', '
            ORDER BY role_job_count DESC, job_title_short
        ) FILTER (WHERE role_rank<=3) AS jobs_by_role
    FROM ranked_pair_roles
    GROUP BY
        skill_id_1,
        skill_1,
        skill_id_2,
        skill_2
    HAVING
        SUM(role_job_count) >= 30
),

eligible_pair_jobs AS (
    SELECT
        spj.skill_id_1,
        spj.skill_id_2,
        spj.job_id,
        spj.salary_year_avg
    FROM skill_pair_jobs AS spj
    INNER JOIN pair_role_stats AS prs
        ON spj.skill_id_1 = prs.skill_id_1
        AND spj.skill_id_2 = prs.skill_id_2
        AND spj.job_title_short = prs.job_title_short
)
SELECT
    epr.skill_1,
    epr.skill_2,
    epr.job_type_count,
    epr.total_jobs,
    epr.jobs_by_role,
    ROUND(AVG(epj.salary_year_avg), 0) AS avg_salary
FROM eligible_pair_roles AS epr
INNER JOIN eligible_pair_jobs AS epj
    ON epr.skill_id_1 = epj.skill_id_1
    AND epr.skill_id_2 = epj.skill_id_2
GROUP BY
    epr.skill_1,
    epr.skill_2,
    epr.job_type_count,
    epr.total_jobs,
    epr.jobs_by_role
ORDER BY
    epr.total_jobs DESC,
    avg_salary DESC
limit 10;
