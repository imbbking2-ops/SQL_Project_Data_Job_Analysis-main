/*
Question: How much does the salary associated with each skill differ from
the salary of jobs in the same role that do not require that skill?

Method:
- Compare jobs within the same job_title_short to control for role.
- Limit the comparison to Data Scientist, Data Analyst, and Data Engineer.
- Use mutually exclusive "with skill" and "without skill" groups.
- Keep a skill-role comparison only when both groups contain at least 10 jobs.
- Keep skills with valid comparisons across at least 2 job types.
- Aggregate the role-level salary differences using an unweighted average, so
  each job type has equal influence regardless of its number of postings.

Interpretation:
- A positive difference indicates a salary premium associated with the skill.
- A negative difference indicates that jobs requiring the skill have a lower
  average salary than the comparison group within the same job type.
- The results show association, not causation.
*/

WITH job_salary_base AS (
    SELECT
        job_id,
        job_title_short,
        salary_year_avg
    FROM job_postings_fact
    WHERE
        salary_year_avg IS NOT NULL
        AND job_title_short IS NOT NULL
),

normalized_skill_jobs AS (
    SELECT DISTINCT
        sj.job_id,
        LOWER(TRIM(sd.skills)) AS skill
    FROM skills_job_dim AS sj
    INNER JOIN skills_dim AS sd
        ON sj.skill_id = sd.skill_id
    WHERE
        sd.skills IS NOT NULL
        AND TRIM(sd.skills) <> ''
),

role_salary_baseline AS (
    SELECT
        job_title_short,
        COUNT(*) AS all_job_count,
        SUM(salary_year_avg) AS all_salary_total
    FROM job_salary_base
    GROUP BY
        job_title_short
),

skill_role_with_stats AS (
    SELECT
        nsj.skill,
        jsb.job_title_short,
        COUNT(*) AS jobs_with_skill,
        SUM(jsb.salary_year_avg) AS salary_total_with_skill
    FROM job_salary_base AS jsb
    INNER JOIN normalized_skill_jobs AS nsj
        ON jsb.job_id = nsj.job_id
    GROUP BY
        nsj.skill,
        jsb.job_title_short
),

skill_role_comparison AS (
    SELECT
        srws.skill,
        srws.job_title_short,
        srws.jobs_with_skill,
        rsb.all_job_count - srws.jobs_with_skill AS jobs_without_skill,
        srws.salary_total_with_skill / srws.jobs_with_skill
            AS avg_salary_with_skill,
        (rsb.all_salary_total - srws.salary_total_with_skill)
            / (rsb.all_job_count - srws.jobs_with_skill)
            AS avg_salary_without_skill
    FROM skill_role_with_stats AS srws
    INNER JOIN role_salary_baseline AS rsb
        ON srws.job_title_short = rsb.job_title_short
    WHERE
        srws.job_title_short IN (
            'Data Scientist',
            'Data Analyst',
            'Data Engineer'
        )
        AND srws.jobs_with_skill >= 10
        AND rsb.all_job_count - srws.jobs_with_skill >= 10
),

skill_role_premium AS (
    SELECT
        skill,
        job_title_short,
        jobs_with_skill,
        jobs_without_skill,
        avg_salary_with_skill,
        avg_salary_without_skill,
        avg_salary_with_skill - avg_salary_without_skill
            AS salary_difference,
        (
            (avg_salary_with_skill - avg_salary_without_skill)
            / NULLIF(avg_salary_without_skill, 0)
        ) * 100 AS salary_difference_pct
    FROM skill_role_comparison
)

SELECT
    skill,
    COUNT(*) AS job_type_count,
    SUM(jobs_with_skill) AS total_jobs_with_skill,

    MAX(
        CASE
            WHEN job_title_short = 'Data Scientist'
            THEN  ROUND(salary_difference, 0)
            || ' (' || ROUND(salary_difference_pct, 2) || '%)'
        END
    ) AS data_scientist_salary_difference,

    MAX(
        CASE
            WHEN job_title_short = 'Data Analyst'
            THEN   ROUND(salary_difference, 0)
            || ' (' || ROUND(salary_difference_pct, 2) || '%)'
        END
    ) AS data_analyst_salary_difference,

    MAX(
        CASE
            WHEN job_title_short = 'Data Engineer'
            THEN   ROUND(salary_difference, 0)
            || ' (' || ROUND(salary_difference_pct, 2) || '%)'
        END
    ) AS data_engineer_salary_difference,

    ROUND(AVG(salary_difference), 0) AS avg_salary_difference,
    ROUND(AVG(salary_difference_pct), 2) AS avg_salary_difference_pct
FROM skill_role_premium
GROUP BY
    skill
HAVING
    COUNT(*) >= 2 and SUM(jobs_with_skill) >=1000
ORDER BY
    avg_salary_difference_pct DESC,
    total_jobs_with_skill DESC
Limit 10;
