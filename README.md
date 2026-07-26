# Data Job Market Analysis with SQL

## 项目背景

本项目是基于 Luke Barousse 的 SQL 课程数据集和课程分析框架完成的独立 SQL 分析项目。

课程原项目主要围绕高薪岗位、热门技能以及兼具需求与薪资的技能展开。本项目在完成课程内容的基础上，进一步从岗位横向比较、技能跨岗位覆盖、双技能组合和技能薪资差异等角度进行分析，尝试回答更贴近求职决策的问题：

- 不同数据岗位在招聘规模、薪资、远程机会和技能要求方面有什么差异？
- 同一项技能在 Data Analyst、Data Scientist 和 Data Engineer 中的需求程度是否相同？
- 哪些技能经常以组合形式出现在招聘要求中？
- 在控制岗位类型后，要求某项技能的职位与不要求该技能的职位存在多大的薪资差异？

本项目使用 PostgreSQL。`project_sql` 和 `advanced_sql` 保存 Luke 课程中的练习与项目内容；本人独立完成的分析位于 `simons_project_data_job_analysis`，查询输出保存在 `sql_result`。

> 本项目中的薪资差异反映招聘数据中的相关关系，不代表某项技能会直接导致薪资上涨。

## 项目结构

```text
.
├── sql_load/                           # 数据库、数据表和数据导入脚本
├── advanced_sql/                       # Luke 课程中的进阶 SQL 练习
├── project_sql/                        # Luke 课程中的原始项目分析
├── simons_project_data_job_analysis/   # 本项目的独立 SQL 分析
├── sql_result/                         # 独立分析的 CSV 查询结果
└── README.md
```

## 数据集与数据表

数据集来自 Luke Barousse SQL 课程，包含以下四个 CSV 文件：

| CSV 文件 | 对应数据表 | 内容 |
|---|---|---|
| `company_dim.csv` | `company_dim` | 公司名称及公司信息 |
| `skills_dim.csv` | `skills_dim` | 技能名称与技能类别 |
| `job_postings_fact.csv` | `job_postings_fact` | 岗位、地点、发布时间、远程状态和薪资等招聘信息 |
| `skills_job_dim.csv` | `skills_job_dim` | 招聘岗位与技能之间的多对多关系 |

数据模型的核心关系为：

```text
company_dim (1) ──── (*) job_postings_fact
                              |
                              | (1)
                              |
                              (*) skills_job_dim (*) ──── (1) skills_dim
```

`job_postings_fact` 以 `job_id` 为主键，通过 `company_id` 关联公司；`skills_job_dim` 使用 `(job_id, skill_id)` 复合主键，将一个岗位关联到多项技能。

## 如何加载数据并创建表

### 1. 准备环境与数据文件

安装 PostgreSQL 和 pgAdmin，并准备上述四个课程 CSV 文件。建议将四个文件放在同一个本地目录中。

### 2. 创建数据库

连接 PostgreSQL 后执行：

```sql
CREATE DATABASE sql_course;
```

也可以直接运行 [`sql_load/1_create_database.sql`](sql_load/1_create_database.sql)。

创建完成后，将数据库连接切换到 `sql_course`，再执行后续脚本。

### 3. 创建数据表

运行 [`sql_load/2_create_tables.sql`](sql_load/2_create_tables.sql)。该脚本将：

- 创建 `company_dim`、`skills_dim`、`job_postings_fact` 和 `skills_job_dim`
- 设置主键、复合主键与外键约束
- 为关联字段创建索引

应在导入 CSV 前先完成表结构创建。

### 4. 修改 CSV 路径并导入数据

打开 [`sql_load/3_modify_tables.sql`](sql_load/3_modify_tables.sql)，将脚本中的本地绝对路径替换为实际数据目录，例如：

```sql
COPY company_dim
FROM 'C:\your_path\company_dim.csv'
WITH (FORMAT csv, HEADER true, DELIMITER ',', ENCODING 'UTF8');
```

按照以下顺序导入，以满足外键依赖：

1. `company_dim`
2. `skills_dim`
3. `job_postings_fact`
4. `skills_job_dim`

如果使用 `COPY` 时出现 `Permission denied`，可在 pgAdmin 的 PSQL Tool 中使用客户端命令 `\copy`：

```sql
\copy company_dim FROM 'C:\your_path\company_dim.csv' WITH (FORMAT csv, HEADER true, DELIMITER ',', ENCODING 'UTF8');
\copy skills_dim FROM 'C:\your_path\skills_dim.csv' WITH (FORMAT csv, HEADER true, DELIMITER ',', ENCODING 'UTF8');
\copy job_postings_fact FROM 'C:\your_path\job_postings_fact.csv' WITH (FORMAT csv, HEADER true, DELIMITER ',', ENCODING 'UTF8');
\copy skills_job_dim FROM 'C:\your_path\skills_job_dim.csv' WITH (FORMAT csv, HEADER true, DELIMITER ',', ENCODING 'UTF8');
```

`COPY` 由 PostgreSQL 服务端读取文件，而 `\copy` 由当前客户端读取文件，因此后者通常更适合导入个人电脑上的文件。

### 5. 验证导入结果

```sql
SELECT COUNT(*) FROM company_dim;
SELECT COUNT(*) FROM skills_dim;
SELECT COUNT(*) FROM job_postings_fact;
SELECT COUNT(*) FROM skills_job_dim;
```

确认四张表均返回记录后，即可依次运行 `simons_project_data_job_analysis` 中的查询。

## 独立 SQL 分析

以下分析统一使用具有有效 `salary_year_avg` 的岗位，以保证年薪指标可比较。因此，结果反映的是“公开年薪的招聘岗位”，不代表数据集中的全部招聘记录。

### 1. 岗位综合比较

**SQL：** [`1_job_comparision.sql`](simons_project_data_job_analysis/1_job_comparision.sql)

**结果：** [`1.csv`](sql_result/1.csv)

<details>
<summary>查看源代码</summary>

```sql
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
        PERCENTILE_CONT(0.5) WITHIN GROUP (
            ORDER BY salary_year_avg
        ) AS median_salary,
        ROUND(
            COUNT(*) FILTER (
                WHERE job_work_from_home = TRUE
            ) * 100.0 / COUNT(*),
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
    FROM job_base AS jb
    INNER JOIN skills_job_dim AS sj
        ON jb.job_id = sj.job_id
    INNER JOIN skills_dim AS sd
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
FROM job_metrics AS jm
LEFT JOIN top_3_skills AS ts
    ON jm.job_title_short = ts.job_title_short
ORDER BY jm.avg_salary DESC;
```

</details>

**分析动机**

只查看最高薪资岗位容易受到极端值影响，也无法反映招聘机会的数量。因此，本分析同时比较不同岗位的招聘数量、平均薪资、中位薪资、远程岗位比例、招聘公司数量以及最常见的三项技能。

**处理方法**

- 过滤未公布年薪的记录
- 使用 `AVG()` 和 `PERCENTILE_CONT()` 同时计算平均薪资与中位薪资
- 使用聚合 `FILTER` 计算远程岗位占比
- 使用 `COUNT(DISTINCT company_id)` 衡量招聘公司的覆盖范围
- 使用 `ROW_NUMBER()` 对每种岗位的技能需求进行排名
- 使用 `STRING_AGG()` 汇总每种岗位需求量最高的三项技能

**主要结果**

- Senior Data Scientist 的平均年薪最高，为 **$154,050**，中位年薪为 **$155,000**。
- Senior Data Engineer 平均年薪为 **$145,867**；Data Scientist 和 Data Engineer 分别为 **$135,929** 和 **$130,267**。
- Data Analyst 的样本量为 **5,463** 个岗位，平均年薪为 **$93,876**，中位年薪为 **$90,000**。
- SQL 和 Python 是多个岗位共同出现的核心技能，但第三项核心技能会随岗位方向变化，例如 Data Analyst 更偏向 Excel，Data Engineer 更偏向 AWS，Data Scientist 更偏向 R。
- 各岗位的远程招聘比例约为 **6.98%–19.87%**，表明公开年薪样本中的远程岗位仍占少数。

### 2. 技能跨岗位需求比较

**SQL：** [`2_skill_comparision.sql`](simons_project_data_job_analysis/2_skill_comparision.sql)

**结果：** [`2.csv`](sql_result/2.csv)

<details>
<summary>查看源代码</summary>

```sql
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
    FROM job_base AS jb
    INNER JOIN skills_job_dim AS sj
        ON jb.job_id = sj.job_id
    INNER JOIN skills_dim AS sd
        ON sj.skill_id = sd.skill_id
),

skill_summary AS (
    SELECT
        skill_id,
        skills,
        COUNT(DISTINCT job_id) AS total_requested_jobs,
        ROUND(AVG(salary_year_avg), 0) AS avg_salary
    FROM skill_base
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
FROM skill_job_counts AS sjc
INNER JOIN skill_summary AS ss
    ON sjc.skill_id = ss.skill_id
INNER JOIN job_totals AS jt
    ON sjc.job_title_short = jt.job_title_short
WHERE ss.total_requested_jobs > 1000
GROUP BY
    sjc.skill_id,
    sjc.skills,
    ss.total_requested_jobs,
    ss.avg_salary
ORDER BY
    job_type_coverage DESC,
    ss.total_requested_jobs DESC,
    ss.avg_salary DESC;
```

</details>

**分析动机**

技能的总招聘数量会受到岗位市场规模影响。例如，某技能在 Data Analyst 中出现次数更多，不一定意味着它在该岗位中的普及率更高。因此，本分析同时计算技能的总需求、岗位类型覆盖度以及在三类核心数据岗位中的需求率。

**处理方法**

- 使用 `COUNT(DISTINCT job_id)` 避免重复计算岗位
- 计算每项技能覆盖的岗位类型数量
- 通过条件聚合将三个岗位的需求量和需求率横向展示
- 使用“要求该技能的岗位数 ÷ 该岗位总数”标准化不同岗位规模
- 仅保留总需求超过 1,000 个岗位的技能，减少小样本干扰

**主要结果**

- SQL 覆盖全部 10 类岗位，在公开年薪样本中共出现于 **12,974** 个岗位；Python 紧随其后，共出现于 **12,883** 个岗位。
- SQL 在 Data Analyst、Data Scientist 和 Data Engineer 中的需求率分别为 **56.43%**、**53.17%** 和 **70.73%**。
- Python 在 Data Scientist 中的需求率达到 **72.76%**，在 Data Engineer 中为 **67.44%**，但在 Data Analyst 中为 **33.68%**。
- Excel 在 Data Analyst 中的需求率为 **39.23%**，明显高于 Data Scientist 的 **10.41%** 和 Data Engineer 的 **5.34%**。
- AWS、Spark、Azure、Java 和 Snowflake 在 Data Engineer 岗位中的需求率明显更高，反映该岗位对云平台和数据基础设施技能的侧重。

### 3. 双技能组合分析

**SQL：** [`3_skill_pair_analysis.sql`](simons_project_data_job_analysis/3_skill_pair_analysis.sql)

**结果：** [`3.csv`](sql_result/3.csv)

<details>
<summary>查看源代码</summary>

```sql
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
    HAVING COUNT(DISTINCT job_id) >= 100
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
        ) FILTER (WHERE role_rank <= 3) AS jobs_by_role
    FROM ranked_pair_roles
    GROUP BY
        skill_id_1,
        skill_1,
        skill_id_2,
        skill_2
    HAVING SUM(role_job_count) >= 30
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
LIMIT 10;
```

</details>

**分析动机**

课程分析以单项技能为主，但实际招聘通常要求候选人同时掌握多项技能。本分析将同一岗位中的技能两两配对，以识别常见技能组合、组合覆盖的岗位类型、各岗位中的出现次数以及对应平均薪资。

**处理方法**

- 对 `skills_job_dim` 进行自连接，生成同一岗位中的两项技能组合
- 使用 `skill_id_1 < skill_id_2` 排除反向重复和自身组合
- 排除名称相同但 `skill_id` 不同的无效组合
- 使用 `COUNT(DISTINCT job_id)` 避免重复计数
- 过滤在单一岗位类型中出现少于 100 次的组合
- 使用窗口函数选出每个组合出现次数最多的三个岗位类型
- 按符合条件的独立岗位计算组合的加权平均薪资

**结果文件状态**

当前仓库中的 `sql_result/3.csv` 与 `sql_result/2.csv` 内容完全相同，尚未包含双技能组合查询的真实输出。需要重新运行 `3_skill_pair_analysis.sql` 并将结果覆盖导出为 `sql_result/3.csv` 后，才能据此总结具体技能组合结论。此处保留状态说明，以避免将错误文件解读为分析结果。

### 4. 技能薪资差异分析

**SQL：** [`4_skill_salary_premium.sql`](simons_project_data_job_analysis/4_skill_salary_premium.sql)

**结果：** [`4.csv`](sql_result/4.csv)

<details>
<summary>查看源代码</summary>

```sql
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
    GROUP BY job_title_short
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
        rsb.all_job_count - srws.jobs_with_skill
            AS jobs_without_skill,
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
            THEN ROUND(salary_difference, 0)
                || ' (' || ROUND(salary_difference_pct, 2) || '%)'
        END
    ) AS data_scientist_salary_difference,
    MAX(
        CASE
            WHEN job_title_short = 'Data Analyst'
            THEN ROUND(salary_difference, 0)
                || ' (' || ROUND(salary_difference_pct, 2) || '%)'
        END
    ) AS data_analyst_salary_difference,
    MAX(
        CASE
            WHEN job_title_short = 'Data Engineer'
            THEN ROUND(salary_difference, 0)
                || ' (' || ROUND(salary_difference_pct, 2) || '%)'
        END
    ) AS data_engineer_salary_difference,
    ROUND(AVG(salary_difference), 0) AS avg_salary_difference,
    ROUND(AVG(salary_difference_pct), 2)
        AS avg_salary_difference_pct
FROM skill_role_premium
GROUP BY skill
HAVING
    COUNT(*) >= 2
    AND SUM(jobs_with_skill) >= 1000
ORDER BY
    avg_salary_difference_pct DESC,
    total_jobs_with_skill DESC
LIMIT 10;
```

</details>

**分析动机**

简单比较不同技能对应的平均薪资，可能只是因为这些技能集中在不同岗位中。为了降低岗位类型造成的混杂影响，本分析在 Data Analyst、Data Scientist 和 Data Engineer 内部分别建立“要求该技能”和“不要求该技能”两个互斥组，再比较二者的平均薪资。

**处理方法**

- 对技能名称执行 `LOWER(TRIM())`，合并大小写或空格差异
- 在相同 `job_title_short` 内建立有技能组和无技能组
- 通过岗位总数与薪资总额推导无技能组，避免为每项技能重复扫描全部数据
- 仅保留两组均至少包含 10 个岗位的比较
- 使用条件聚合展示三个核心岗位各自的薪资差异
- 对岗位层面的薪资差异进行非加权平均，使三类岗位具有相同影响力
- 最终保留至少覆盖两个岗位类型且技能岗位总数不少于 1,000 的技能

**主要结果**

- Kafka 的三岗位平均薪资差异最高，为 **+$18,728（+18.08%）**。
- Scala 和 Spark 分别对应 **+14.27%** 和 **+11.96%** 的平均薪资差异。
- Snowflake 对应 **+10.83%** 的平均薪资差异，Python 对应 **+7.75%**。
- 多项工程类技能在 Data Analyst 岗位中的薪资差异尤其明显，例如 Kafka 为 **+38.87%**、Scala 为 **+23.32%**、Spark 为 **+21.25%**。
- 同一技能的方向并不总是一致。例如 NoSQL 和 Databricks 在部分岗位中呈负差异，说明技能价值与具体岗位环境有关，不能只依赖跨岗位总体平均值。

这些结果只能说明技能要求与薪资之间存在关联。岗位级别、工作地点、公司规模、经验要求和样本构成等变量仍可能共同影响薪资。

## 本项目的 SQL 技能应用

| 技能 | 在项目中的应用 |
|---|---|
| 多表连接 | 连接岗位、公司、技能以及岗位技能关系表 |
| 多对多关系分析 | 从 `skills_job_dim` 分析一个岗位对应多项技能的关系 |
| Self Join | 将同一岗位中的技能两两组合 |
| Common Table Expressions | 将复杂分析拆分为可验证、可复用的多个计算阶段 |
| 条件聚合 | 使用 `CASE WHEN` 将不同岗位的指标转换为横向列 |
| 聚合过滤 | 使用 `FILTER` 和 `HAVING` 计算条件指标并控制样本量 |
| 窗口函数 | 使用 `ROW_NUMBER()` 完成分组排名和 Top-N 筛选 |
| 描述性统计 | 计算计数、平均数、中位数、比例和薪资差异 |
| 字符串聚合 | 使用 `STRING_AGG()` 将岗位或技能排名汇总为可读结果 |
| 数据标准化 | 使用 `LOWER()`、`TRIM()` 和 `DISTINCT` 处理重复及格式差异 |
| 防止除零 | 使用 `NULLIF()` 提高比例计算的健壮性 |
| 性能意识 | 通过预聚合总量推导对照组，减少重复扫描与连接 |
| 数据质量控制 | 过滤空薪资、空岗位、低样本组合及重复技能 |
| 结果解释 | 区分平均数与中位数、数量与需求率、相关关系与因果关系 |

## 分析限制

- 只有公开 `salary_year_avg` 的岗位进入薪资分析，可能存在样本选择偏差。
- 平均薪资容易受到极端值影响，因此岗位比较同时提供中位数。
- 招聘信息中的技能是岗位要求，不代表员工实际使用技能的频率。
- 薪资差异分析没有进一步控制地点、资历、公司和工作方式等变量。
- 当前 `sql_result/3.csv` 需要重新导出后才能完成技能组合的结果解读。
