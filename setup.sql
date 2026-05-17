-- ============================================================================
-- CORTEX AGENT EVALUATIONS - COMPLETE HANDS-ON GUIDE
-- ============================================================================
-- This guide walks through setting up and running Cortex Agent Evaluations
-- from scratch. Execute each section step-by-step.
--
-- Prerequisites:
--   - ACCOUNTADMIN role access
--   - A warehouse (we use LAB_WH here)
--   - Cross-region inference enabled (for evaluation LLM judges)
-- ============================================================================


-- ============================================================================
-- STEP 1: ENABLE CROSS-REGION INFERENCE
-- ============================================================================
-- Cortex Agent Evaluations require cross-region inference for the LLM judges.

USE ROLE ACCOUNTADMIN;

ALTER ACCOUNT SET CORTEX_ENABLED_CROSS_REGION = 'ANY_REGION';


-- ============================================================================
-- STEP 2: CREATE WAREHOUSE, DATABASE AND SCHEMA
-- ============================================================================

CREATE WAREHOUSE IF NOT EXISTS LAB_WH
    WAREHOUSE_SIZE = 'XSMALL'
    AUTO_SUSPEND = 60
    AUTO_RESUME = TRUE
    INITIALLY_SUSPENDED = TRUE;

CREATE OR REPLACE DATABASE CORTEX_AGENT_EVAL_DB;
CREATE OR REPLACE SCHEMA CORTEX_AGENT_EVAL_DB.AGENT_EVAL;

USE DATABASE CORTEX_AGENT_EVAL_DB;
USE SCHEMA AGENT_EVAL;


-- ============================================================================
-- STEP 3: CREATE A DEDICATED ROLE FOR EVALUATION
-- ============================================================================

CREATE OR REPLACE ROLE CORTEX_EVAL_ROLE;

GRANT ROLE CORTEX_EVAL_ROLE TO ROLE ACCOUNTADMIN;

GRANT USAGE ON DATABASE CORTEX_AGENT_EVAL_DB TO ROLE CORTEX_EVAL_ROLE;
GRANT USAGE ON SCHEMA CORTEX_AGENT_EVAL_DB.AGENT_EVAL TO ROLE CORTEX_EVAL_ROLE;
GRANT ALL PRIVILEGES ON SCHEMA CORTEX_AGENT_EVAL_DB.AGENT_EVAL TO ROLE CORTEX_EVAL_ROLE;

GRANT USAGE ON WAREHOUSE LAB_WH TO ROLE CORTEX_EVAL_ROLE;
GRANT EXECUTE TASK ON ACCOUNT TO ROLE CORTEX_EVAL_ROLE;

GRANT DATABASE ROLE SNOWFLAKE.CORTEX_USER TO ROLE CORTEX_EVAL_ROLE;

GRANT APPLICATION ROLE SNOWFLAKE.AI_OBSERVABILITY_READER TO ROLE CORTEX_EVAL_ROLE;

GRANT CREATE AGENT ON SCHEMA CORTEX_AGENT_EVAL_DB.AGENT_EVAL TO ROLE CORTEX_EVAL_ROLE;
GRANT CREATE DATASET ON SCHEMA CORTEX_AGENT_EVAL_DB.AGENT_EVAL TO ROLE CORTEX_EVAL_ROLE;
GRANT CREATE CORTEX SEARCH SERVICE ON SCHEMA CORTEX_AGENT_EVAL_DB.AGENT_EVAL TO ROLE CORTEX_EVAL_ROLE;
GRANT CREATE TABLE ON SCHEMA CORTEX_AGENT_EVAL_DB.AGENT_EVAL TO ROLE CORTEX_EVAL_ROLE;
GRANT CREATE FILE FORMAT ON SCHEMA CORTEX_AGENT_EVAL_DB.AGENT_EVAL TO ROLE CORTEX_EVAL_ROLE;
GRANT CREATE STAGE ON SCHEMA CORTEX_AGENT_EVAL_DB.AGENT_EVAL TO ROLE CORTEX_EVAL_ROLE;
GRANT CREATE TASK ON SCHEMA CORTEX_AGENT_EVAL_DB.AGENT_EVAL TO ROLE CORTEX_EVAL_ROLE;
GRANT CREATE VIEW ON SCHEMA CORTEX_AGENT_EVAL_DB.AGENT_EVAL TO ROLE CORTEX_EVAL_ROLE;
GRANT CREATE SEMANTIC VIEW ON SCHEMA CORTEX_AGENT_EVAL_DB.AGENT_EVAL TO ROLE CORTEX_EVAL_ROLE;


-- ============================================================================
-- STEP 4: SWITCH TO EVALUATION ROLE
-- ============================================================================

USE ROLE CORTEX_EVAL_ROLE;
USE DATABASE CORTEX_AGENT_EVAL_DB;
USE SCHEMA AGENT_EVAL;
USE WAREHOUSE LAB_WH;


-- ============================================================================
-- STEP 5: CREATE SAMPLE DATA - COMPANY KNOWLEDGE BASE (for Cortex Search)
-- ============================================================================
-- We'll create a simple company FAQ/policy document table for the agent
-- to search through (unstructured data tool).

CREATE OR REPLACE TABLE CORTEX_AGENT_EVAL_DB.AGENT_EVAL.COMPANY_POLICIES (
    policy_id INT,
    category VARCHAR,
    title VARCHAR,
    content VARCHAR
);

INSERT INTO CORTEX_AGENT_EVAL_DB.AGENT_EVAL.COMPANY_POLICIES VALUES
(1, 'HR', 'Remote Work Policy', 'Employees are allowed to work remotely up to 3 days per week. Remote work requests must be approved by the direct manager. Employees must be available during core hours of 10 AM to 4 PM in their local timezone.'),
(2, 'HR', 'Vacation Policy', 'Full-time employees receive 20 days of paid vacation per year. Vacation requests must be submitted at least 2 weeks in advance. Unused vacation days can be carried over up to a maximum of 5 days into the next year.'),
(3, 'IT', 'Password Policy', 'Passwords must be at least 12 characters long and include uppercase, lowercase, numbers, and special characters. Passwords must be changed every 90 days. Multi-factor authentication is required for all systems.'),
(4, 'IT', 'Software Installation Policy', 'Only approved software from the company catalog can be installed on work devices. Requests for new software must go through the IT approval process which takes 3-5 business days.'),
(5, 'Finance', 'Expense Reimbursement Policy', 'Expense reports must be submitted within 30 days of the expense. Receipts are required for all expenses over $25. Travel expenses require pre-approval from the department head.'),
(6, 'Finance', 'Corporate Card Policy', 'Corporate cards are issued to employees at manager level and above. Monthly credit limit is $5000. All charges must be reconciled within 5 business days of the statement date.'),
(7, 'HR', 'Onboarding Process', 'New employees must complete onboarding within the first 5 business days. This includes IT setup, compliance training, and meeting with HR. Each new hire is assigned a buddy for the first 90 days.'),
(8, 'Security', 'Data Classification Policy', 'Company data is classified into 4 levels: Public, Internal, Confidential, and Restricted. All employees must complete annual data handling training. Restricted data requires encryption at rest and in transit.');


-- ============================================================================
-- STEP 6: CREATE SAMPLE DATA - SALES METRICS (for Cortex Analyst / Semantic View)
-- ============================================================================
-- Structured data for the Cortex Analyst tool.

CREATE OR REPLACE TABLE CORTEX_AGENT_EVAL_DB.AGENT_EVAL.SALES_DATA (
    sale_date DATE,
    region VARCHAR,
    product_category VARCHAR,
    product_name VARCHAR,
    units_sold INT,
    revenue DECIMAL(12,2),
    cost DECIMAL(12,2)
);

INSERT INTO CORTEX_AGENT_EVAL_DB.AGENT_EVAL.SALES_DATA VALUES
('2025-01-15', 'North America', 'Electronics', 'Laptop Pro', 150, 225000.00, 135000.00),
('2025-01-15', 'Europe', 'Electronics', 'Laptop Pro', 80, 120000.00, 72000.00),
('2025-01-15', 'Asia Pacific', 'Electronics', 'Laptop Pro', 200, 300000.00, 180000.00),
('2025-02-10', 'North America', 'Software', 'CloudSync', 500, 50000.00, 10000.00),
('2025-02-10', 'Europe', 'Software', 'CloudSync', 350, 35000.00, 7000.00),
('2025-02-10', 'Asia Pacific', 'Software', 'CloudSync', 600, 60000.00, 12000.00),
('2025-03-05', 'North America', 'Electronics', 'SmartWatch X', 300, 90000.00, 45000.00),
('2025-03-05', 'Europe', 'Electronics', 'SmartWatch X', 250, 75000.00, 37500.00),
('2025-03-05', 'Asia Pacific', 'Electronics', 'SmartWatch X', 400, 120000.00, 60000.00),
('2025-04-20', 'North America', 'Software', 'DataVault', 200, 100000.00, 20000.00),
('2025-04-20', 'Europe', 'Software', 'DataVault', 150, 75000.00, 15000.00),
('2025-04-20', 'Asia Pacific', 'Software', 'DataVault', 250, 125000.00, 25000.00);


-- ============================================================================
-- STEP 7: CREATE CORTEX SEARCH SERVICE (Unstructured Data Tool)
-- ============================================================================
-- This enables the agent to search company policies using natural language.

CREATE OR REPLACE CORTEX SEARCH SERVICE CORTEX_AGENT_EVAL_DB.AGENT_EVAL.POLICY_SEARCH_SERVICE
    ON content
    ATTRIBUTES category, title
    WAREHOUSE = LAB_WH
    TARGET_LAG = '1 hour'
AS (
    SELECT
        content,
        category,
        title,
        policy_id
    FROM CORTEX_AGENT_EVAL_DB.AGENT_EVAL.COMPANY_POLICIES
);


-- ============================================================================
-- STEP 8: CREATE SEMANTIC VIEW (Structured Data Tool for Cortex Analyst)
-- ============================================================================
-- The semantic view tells Cortex Analyst how to query our sales data.
-- We use SYSTEM$CREATE_SEMANTIC_VIEW_FROM_YAML which accepts YAML format.

CALL SYSTEM$CREATE_SEMANTIC_VIEW_FROM_YAML(
  'CORTEX_AGENT_EVAL_DB.AGENT_EVAL',
  $$
  name: SALES_SEMANTIC_VIEW
  description: "Semantic model for company sales data analysis"
  tables:
    - name: SALES_DATA
      description: "Contains sales transactions with revenue, cost, and units sold"
      base_table:
        database: CORTEX_AGENT_EVAL_DB
        schema: AGENT_EVAL
        table: SALES_DATA
      dimensions:
        - name: SALE_DATE
          description: "Date of the sale"
          expr: SALE_DATE
          data_type: DATE
        - name: REGION
          description: "Geographic region: North America, Europe, or Asia Pacific"
          expr: REGION
          data_type: VARCHAR
        - name: PRODUCT_CATEGORY
          description: "Product category: Electronics or Software"
          expr: PRODUCT_CATEGORY
          data_type: VARCHAR
        - name: PRODUCT_NAME
          description: "Name of the product sold"
          expr: PRODUCT_NAME
          data_type: VARCHAR
      metrics:
        - name: TOTAL_REVENUE
          description: "Total revenue from sales in USD"
          expr: SUM(REVENUE)
        - name: TOTAL_COST
          description: "Total cost of goods sold in USD"
          expr: SUM(COST)
        - name: TOTAL_UNITS_SOLD
          description: "Total number of units sold"
          expr: SUM(UNITS_SOLD)
        - name: TOTAL_PROFIT
          description: "Total profit (revenue minus cost) in USD"
          expr: SUM(REVENUE - COST)
  verified_queries:
    - name: "total_revenue_by_region"
      question: "What is the total revenue by region?"
      sql: "SELECT REGION, SUM(REVENUE) AS TOTAL_REVENUE FROM __SALES_DATA GROUP BY REGION ORDER BY TOTAL_REVENUE DESC"
      verified_at: 1715000000
    - name: "top_product_by_units"
      question: "Which product sold the most units?"
      sql: "SELECT PRODUCT_NAME, SUM(UNITS_SOLD) AS TOTAL_UNITS FROM __SALES_DATA GROUP BY PRODUCT_NAME ORDER BY TOTAL_UNITS DESC LIMIT 1"
      verified_at: 1715000000
  $$
);


-- ============================================================================
-- STEP 9: GRANT REQUIRED PRIVILEGES ON CREATED OBJECTS
-- ============================================================================

GRANT SELECT ON TABLE CORTEX_AGENT_EVAL_DB.AGENT_EVAL.SALES_DATA TO ROLE CORTEX_EVAL_ROLE;
GRANT USAGE ON CORTEX SEARCH SERVICE CORTEX_AGENT_EVAL_DB.AGENT_EVAL.POLICY_SEARCH_SERVICE TO ROLE CORTEX_EVAL_ROLE;
GRANT REFERENCES, SELECT ON SEMANTIC VIEW CORTEX_AGENT_EVAL_DB.AGENT_EVAL.SALES_SEMANTIC_VIEW TO ROLE CORTEX_EVAL_ROLE;


-- ============================================================================
-- STEP 10: CREATE THE CORTEX AGENT
-- ============================================================================
-- This agent combines both Cortex Search (unstructured) and Cortex Analyst (structured).

CREATE OR REPLACE AGENT CORTEX_AGENT_EVAL_DB.AGENT_EVAL.COMPANY_ASSISTANT_AGENT
  COMMENT = 'Company assistant agent for evaluating Cortex Agent Evaluations feature'
  FROM SPECIFICATION
  $$
  models:
    orchestration: auto

  orchestration:
    budget:
      seconds: 30
      tokens: 16000

  instructions:
    response: "You are a helpful company assistant. Answer questions about company policies clearly and concisely. For sales data questions, provide specific numbers. Always be factual and cite the source when possible."
    orchestration: "For questions about company policies, HR, IT, security, or finance procedures, use the PolicySearch tool. For questions about sales data, revenue, costs, units sold, or business metrics, use the SalesAnalyst tool."
    sample_questions:
      - question: "What is the remote work policy?"
      - question: "What is the total revenue by region?"
      - question: "How do I get new software installed?"

  tools:
    - tool_spec:
        type: "cortex_analyst_text_to_sql"
        name: "SalesAnalyst"
        description: "Analyzes structured sales data including revenue, costs, units sold, profit, and product performance across regions. Use for any quantitative business metrics questions."
    - tool_spec:
        type: "cortex_search"
        name: "PolicySearch"
        description: "Searches company policy documents including HR policies, IT policies, security policies, and finance policies. Use for any questions about company procedures, rules, or guidelines."

  tool_resources:
    SalesAnalyst:
      semantic_view: "CORTEX_AGENT_EVAL_DB.AGENT_EVAL.SALES_SEMANTIC_VIEW"
      execution_environment:
        type: "warehouse"
        warehouse: "LAB_WH"
    PolicySearch:
      search_service: "CORTEX_AGENT_EVAL_DB.AGENT_EVAL.POLICY_SEARCH_SERVICE"
      title_column: "title"
  $$;


-- ============================================================================
-- STEP 11: GRANT MONITOR PRIVILEGE ON THE AGENT (required for evaluations)
-- ============================================================================

GRANT MONITOR ON AGENT CORTEX_AGENT_EVAL_DB.AGENT_EVAL.COMPANY_ASSISTANT_AGENT TO ROLE CORTEX_EVAL_ROLE;
GRANT USAGE ON AGENT CORTEX_AGENT_EVAL_DB.AGENT_EVAL.COMPANY_ASSISTANT_AGENT TO ROLE CORTEX_EVAL_ROLE;


-- ============================================================================
-- STEP 12: TEST THE AGENT (Optional - verify it works before evaluation)
-- ============================================================================
-- Run a quick test query against the agent to ensure it's working.

SELECT TRY_PARSE_JSON(
    SNOWFLAKE.CORTEX.DATA_AGENT_RUN(
        'CORTEX_AGENT_EVAL_DB.AGENT_EVAL.COMPANY_ASSISTANT_AGENT',
        $${
            "messages": [
                {
                    "role": "user",
                    "content": [
                        { "type": "text", "text": "What is the remote work policy?" }
                    ]
                }
            ]
        }$$
    )
) AS agent_response;


-- ============================================================================
-- STEP 13: CREATE EVALUATION DATA TABLE
-- ============================================================================
-- This table contains input queries and ground truth expected answers.
-- The ground truth helps the LLM judge assess answer correctness.

CREATE OR REPLACE TABLE CORTEX_AGENT_EVAL_DB.AGENT_EVAL.EVAL_DATA (
    input_query VARCHAR,
    ground_truth VARIANT
);

INSERT INTO CORTEX_AGENT_EVAL_DB.AGENT_EVAL.EVAL_DATA
SELECT 'What is the remote work policy?',
       PARSE_JSON('{"ground_truth_output": "Employees can work remotely up to 3 days per week. Remote work requires manager approval. Employees must be available during core hours of 10 AM to 4 PM in their local timezone."}');

INSERT INTO CORTEX_AGENT_EVAL_DB.AGENT_EVAL.EVAL_DATA
SELECT 'How many vacation days do employees get?',
       PARSE_JSON('{"ground_truth_output": "Full-time employees receive 20 days of paid vacation per year. Vacation requests must be submitted at least 2 weeks in advance. Up to 5 unused days can be carried over to the next year."}');

INSERT INTO CORTEX_AGENT_EVAL_DB.AGENT_EVAL.EVAL_DATA
SELECT 'What are the password requirements?',
       PARSE_JSON('{"ground_truth_output": "Passwords must be at least 12 characters long and include uppercase, lowercase, numbers, and special characters. They must be changed every 90 days. Multi-factor authentication is required for all systems."}');

INSERT INTO CORTEX_AGENT_EVAL_DB.AGENT_EVAL.EVAL_DATA
SELECT 'What is the total revenue across all regions?',
       PARSE_JSON('{"ground_truth_output": "The total revenue across all regions is $1,375,000. This includes North America ($465,000), Europe ($305,000), and Asia Pacific ($605,000)."}');

INSERT INTO CORTEX_AGENT_EVAL_DB.AGENT_EVAL.EVAL_DATA
SELECT 'Which product has the highest total revenue?',
       PARSE_JSON('{"ground_truth_output": "Laptop Pro has the highest total revenue at $645,000 across all regions."}');

INSERT INTO CORTEX_AGENT_EVAL_DB.AGENT_EVAL.EVAL_DATA
SELECT 'What is the expense reimbursement policy?',
       PARSE_JSON('{"ground_truth_output": "Expense reports must be submitted within 30 days. Receipts are required for expenses over $25. Travel expenses require pre-approval from the department head."}');


-- Verify the evaluation data
SELECT * FROM CORTEX_AGENT_EVAL_DB.AGENT_EVAL.EVAL_DATA;


-- ============================================================================
-- STEP 14: CREATE THE EVALUATION DATASET
-- ============================================================================
-- Convert the table into a Snowflake Dataset object for evaluation.

CALL SYSTEM$CREATE_EVALUATION_DATASET(
    'Cortex Agent',
    'CORTEX_AGENT_EVAL_DB.AGENT_EVAL.EVAL_DATA',
    'CORTEX_AGENT_EVAL_DB.AGENT_EVAL.COMPANY_AGENT_EVAL_DATASET',
    OBJECT_CONSTRUCT(
        'query_text', 'INPUT_QUERY',
        'expected_tools', 'GROUND_TRUTH'
    )
);

-- Verify dataset was created
SHOW DATASETS IN SCHEMA CORTEX_AGENT_EVAL_DB.AGENT_EVAL;


-- ============================================================================
-- STEP 15: CREATE FILE FORMAT AND STAGE FOR YAML CONFIG
-- ============================================================================
-- The evaluation configuration YAML must be uploaded to a stage.

CREATE OR REPLACE FILE FORMAT CORTEX_AGENT_EVAL_DB.AGENT_EVAL.YAML_FILE_FORMAT
    TYPE = 'CSV'
    FIELD_DELIMITER = NONE
    RECORD_DELIMITER = '\n'
    SKIP_HEADER = 0
    FIELD_OPTIONALLY_ENCLOSED_BY = NONE
    ESCAPE_UNENCLOSED_FIELD = NONE;

CREATE OR REPLACE STAGE CORTEX_AGENT_EVAL_DB.AGENT_EVAL.EVAL_CONFIG_STAGE
    FILE_FORMAT = CORTEX_AGENT_EVAL_DB.AGENT_EVAL.YAML_FILE_FORMAT;


-- ============================================================================
-- STEP 16: UPLOAD EVALUATION YAML CONFIG TO STAGE
-- ============================================================================
-- Since we're in a workspace, we'll create the YAML file here and copy it
-- to the stage. First, create the YAML content in a worksheet-compatible way.
--
-- NOTE: Create a file named "agent_eval_config.yaml" in your workspace with
-- the content shown below, then copy it to the stage.
--
-- ---- YAML FILE CONTENT (save as agent_eval_config.yaml) ----
--
-- evaluation:
--   agent_params:
--     agent_name: "CORTEX_AGENT_EVAL_DB.AGENT_EVAL.COMPANY_ASSISTANT_AGENT"
--     agent_type: "CORTEX AGENT"
--   run_params:
--     label: "Baseline evaluation"
--     description: "First evaluation run to establish baseline metrics"
--   source_metadata:
--     type: "dataset"
--     dataset_name: "CORTEX_AGENT_EVAL_DB.AGENT_EVAL.COMPANY_AGENT_EVAL_DATASET"
--
-- metrics:
--   - "answer_correctness"
--   - "logical_consistency"
--   - name: "relevance"
--     score_ranges:
--       min_score: [1, 3]
--       median_score: [4, 6]
--       max_score: [7, 10]
--     prompt: |
--       Evaluate the relevance of the agent's response to the user's query.
--       Rate from 1-10 where:
--       1 = Completely irrelevant
--       4 = Somewhat relevant
--       7 = Mostly relevant
--       10 = Highly relevant and on-topic
--
--       User query: {{input}}
--       Agent output: {{output}}
--       Expected answer: {{ground_truth}}
--
--       Consider:
--       - Does the response directly address the question asked?
--       - Is the information accurate based on the expected answer?
--       - Is the response concise and free from hallucinations?
--
-- ---- END OF YAML FILE ----

-- After creating the YAML file in your workspace, copy it to the stage:
COPY FILES INTO @CORTEX_AGENT_EVAL_DB.AGENT_EVAL.EVAL_CONFIG_STAGE
    FROM 'snow://workspace/USER$.PUBLIC.DEFAULT$/versions/live'
    FILES=('agent_eval_config.yaml');

-- Verify the file was uploaded
LIST @CORTEX_AGENT_EVAL_DB.AGENT_EVAL.EVAL_CONFIG_STAGE;


-- ============================================================================
-- STEP 17: RUN THE EVALUATION
-- ============================================================================
-- Start the evaluation run using the YAML config.

CALL EXECUTE_AI_EVALUATION(
    'START',
    OBJECT_CONSTRUCT('run_name', 'baseline-run-1'),
    '@CORTEX_AGENT_EVAL_DB.AGENT_EVAL.EVAL_CONFIG_STAGE/agent_eval_config.yaml'
);


-- ============================================================================
-- STEP 18: CHECK EVALUATION STATUS
-- ============================================================================
-- Poll this until status shows COMPLETED or PARTIALLY_COMPLETED.
-- Keep running Step 18 repeatedly (every 30-60 seconds) until the STATUS column shows COMPLETED or PARTIALLY_COMPLETED. It goes through these stages:

-- CREATED → just started
-- INVOCATION_IN_PROGRESS → agent is running against each eval query
-- INVOCATION_COMPLETED → all agent responses generated
-- COMPUTATION_IN_PROGRESS → LLM judges are scoring the responses
-- COMPLETED → done, move to Step 19
-- Once you see COMPLETED, proceed to Step 19 to view the results.

CALL EXECUTE_AI_EVALUATION(
    'STATUS',
    OBJECT_CONSTRUCT('run_name', 'baseline-run-1'),
    '@CORTEX_AGENT_EVAL_DB.AGENT_EVAL.EVAL_CONFIG_STAGE/agent_eval_config.yaml'
);


-- ============================================================================
-- STEP 19: VIEW EVALUATION RESULTS
-- ============================================================================
-- Once the run is completed, retrieve the detailed results.

SELECT * FROM TABLE(SNOWFLAKE.LOCAL.GET_AI_EVALUATION_DATA(
    'CORTEX_AGENT_EVAL_DB',
    'AGENT_EVAL',
    'COMPANY_ASSISTANT_AGENT',
    'CORTEX AGENT',
    'baseline-run-1')
);


-- ============================================================================
-- STEP 20: ANALYZE EVALUATION METRICS
-- ============================================================================
-- Summarize scores by metric.

SELECT
    METRIC_NAME,
    METRIC_TYPE,
    COUNT(*) AS num_records,
    AVG(EVAL_AGG_SCORE) AS avg_score,
    MIN(EVAL_AGG_SCORE) AS min_score,
    MAX(EVAL_AGG_SCORE) AS max_score
FROM TABLE(SNOWFLAKE.LOCAL.GET_AI_EVALUATION_DATA(
    'CORTEX_AGENT_EVAL_DB',
    'AGENT_EVAL',
    'COMPANY_ASSISTANT_AGENT',
    'CORTEX AGENT',
    'baseline-run-1')
)
GROUP BY METRIC_NAME, METRIC_TYPE
ORDER BY METRIC_NAME;


-- ============================================================================
-- STEP 21: VIEW DETAILED RESULTS PER INPUT QUERY
-- ============================================================================
-- See how the agent performed on each individual question.

SELECT
    INPUT,
    OUTPUT,
    GROUND_TRUTH,
    METRIC_NAME,
    EVAL_AGG_SCORE,
    DURATION_MS
FROM TABLE(SNOWFLAKE.LOCAL.GET_AI_EVALUATION_DATA(
    'CORTEX_AGENT_EVAL_DB',
    'AGENT_EVAL',
    'COMPANY_ASSISTANT_AGENT',
    'CORTEX AGENT',
    'baseline-run-1')
)
ORDER BY INPUT, METRIC_NAME;


-- ============================================================================
-- STEP 22: CHECK FOR ERRORS/WARNINGS
-- ============================================================================

SELECT * FROM TABLE(SNOWFLAKE.LOCAL.GET_AI_OBSERVABILITY_LOGS(
    'CORTEX_AGENT_EVAL_DB',
    'AGENT_EVAL',
    'COMPANY_ASSISTANT_AGENT',
    'CORTEX AGENT')
)
WHERE TRUE
    AND (record:"severity_text" = 'ERROR' OR record:"severity_text" = 'WARN')
    AND record_attributes:"snow.ai.observability.run.name" = 'baseline-run-1';


-- ============================================================================
-- CLEANUP (Run this only when you want to remove everything)
-- ============================================================================
-- USE ROLE ACCOUNTADMIN;
-- DROP DATABASE IF EXISTS CORTEX_AGENT_EVAL_DB;
-- DROP ROLE IF EXISTS CORTEX_EVAL_ROLE;


-- ============================================================================
-- SUMMARY OF WHAT WAS CREATED:
-- ============================================================================
-- 1. Database: CORTEX_AGENT_EVAL_DB
-- 2. Schema: CORTEX_AGENT_EVAL_DB.AGENT_EVAL
-- 3. Role: CORTEX_EVAL_ROLE (with all necessary privileges)
-- 4. Tables:
--    - COMPANY_POLICIES (unstructured policy docs)
--    - SALES_DATA (structured sales metrics)
--    - EVAL_DATA (evaluation inputs + ground truth)
-- 5. Cortex Search Service: POLICY_SEARCH_SERVICE
-- 6. Semantic View: SALES_SEMANTIC_VIEW
-- 7. Cortex Agent: COMPANY_ASSISTANT_AGENT
-- 8. Evaluation Dataset: COMPANY_AGENT_EVAL_DATASET
-- 9. Stage: EVAL_CONFIG_STAGE (with YAML config)
-- 10. Evaluation Run: baseline-run-1
--
-- METRICS EVALUATED:
--   - answer_correctness (system metric - compares output to ground truth)
--   - logical_consistency (system metric - reference-free, checks reasoning)
--   - relevance (custom metric - rates 1-10 on response relevance)
-- ============================================================================
