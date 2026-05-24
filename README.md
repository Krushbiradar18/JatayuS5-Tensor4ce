# Agentic AI for Intelligent Credit Risk Assessment & Loan Approval  

## ARIA AI: Agentic Risk Intelligence & Analytics

### Team Tensor4ce

ARIA is an autonomous multi-agent AI system for end-to-end loan underwriting. Four specialist AI agents (Credit Risk, Fraud Detection, Compliance, Portfolio) are coordinated by a CrewAI orchestrator powered by Google Gemini. A React-based officer dashboard provides the human-in-the-loop review layer.

---

## Table of Contents

- [Architecture](#architecture)
- [Tech Stack](#tech-stack)
- [Project Structure](#project-structure)
- [Prerequisites](#prerequisites)
- [Setup](#setup)
- [Configuration](#configuration)
- [Running the App](#running-the-app)
- [Demo Accounts](#demo-accounts)
- [Demo Application Data](#demo-application-data)
- [Key Modules](#key-modules)
- [API Reference](#api-reference)
- [Agent Protocol (A2A)](#agent-protocol-a2a)
- [Database Schema](#database-schema)
- [Team](#team)

---

## Architecture

```
Frontend (React + Vite)
    │
    ▼  REST / JSON
FastAPI Backend (main.py)
    │
    ├── Document OCR  ──────────────────  PaddleOCR (Aadhaar / PAN images)
    ├── Identity Gate ──────────────────  verification/verifier.py
    │
    ▼  (async background task)
Data Intelligence Layer  (dil.py)
    │   Bureau enrichment · Feature engineering · FeatureStore
    ▼
CrewAI Orchestrator  (orchestration/crew.py)
    │   Gemini 2.5 Flash — plans & dispatches agents via MCP tools
    │
    ├──► Credit Risk Agent    /agents/credit_risk   (LangGraph + XGBoost + SHAP)
    ├──► Fraud Detection Agent /agents/fraud         (LangGraph + IsolationForest)
    ├──► Compliance Agent     /agents/compliance    (LangGraph + RBI rules + LLM)
    └──► Portfolio Agent      /agents/portfolio     (LangGraph + portfolio API)
    │
    ▼  A2A output store → decision matrix
FinalDecision  ──────────────────────────  crew_runner.py
    │
    ▼
PostgreSQL  (applications · decisions · officer_actions · audit_log)
    │
    ▼  pgvector extension
compliance_kb_embeddings  ── RAG semantic search (384-dim HNSW index)
```

Each specialist agent is a self-contained FastAPI sub-app mounted at `/agents/<name>`, implementing the A2A protocol (`/.well-known/agent.json` + `/a2a/tasks/send`).

**Execution modes:**

| Mode | When | Behaviour |
|---|---|---|
| **Full Agentic** | `GEMINI_API_KEY` set + `LLM_USAGE_MODE=FULL` | CrewAI LLM manager autonomously dispatches agents |
| **Direct LangGraph** | No LLM key or `LLM_USAGE_MODE=FALLBACK` | All 4 agents run sequentially; same outputs, no LLM manager |

---

## Tech Stack

**Backend**

| Package | Purpose |
|---|---|
| `fastapi` + `uvicorn` | REST API server; hosts all A2A sub-apps |
| `crewai` | LLM orchestrator (manager agent) |
| `langgraph` + `langchain-core` | Specialist agent state machines |
| `langchain-google-genai` + `litellm` | Gemini 2.5 Flash LLM integration |
| `xgboost` + `shap` | Credit scoring + feature attribution |
| `scikit-learn` | IsolationForest fraud detection |
| `paddleocr` + `pymupdf` | Document OCR (Aadhaar, PAN images/PDFs) |
| `sqlalchemy` + `psycopg2-binary` | PostgreSQL ORM + driver |
| `pgvector` | Vector embeddings for RAG compliance search |
| `sentence-transformers` | Embedding model for compliance KB (384-dim) |
| `pydantic` v2 | Schema validation (ApplicationContext, FeatureVector) |
| `pyyaml` | Compliance rules config |
| `pandas` + `openpyxl` | CIBIL dataset loading |
| `python-jose` | JWT auth for officer routes |

**Frontend**

| Package | Purpose |
|---|---|
| `react` 18 + `typescript` | UI framework |
| `vite` 5 | Dev server / build tool (port 8080) |
| `tailwindcss` + `shadcn/ui` | Styling + component library |
| `react-router-dom` 6 | Routing |
| `@tanstack/react-query` | Server state management |
| `react-hook-form` + `zod` | Form validation |
| `recharts` | Analytics charts |

---

## Project Structure

```
Tensor4ce-Jatayu-POC/
├── backend/
│   ├── main.py                 # FastAPI app — routes, startup, A2A sub-app mounts
│   ├── orchestrator.py         # Pipeline runner: CrewAI mode + direct LangGraph fallback
│   ├── dil.py                  # Data Intelligence Layer (8-stage enrichment pipeline)
│   ├── agent_adapters.py       # Bridges orchestrator ↔ specialist agents
│   ├── agents_base.py          # Shared state: compliance rules, portfolio data
│   ├── crew_runner.py          # Decision matrix → FinalDecision builder
│   ├── schemas.py              # Pydantic models: ApplicationContext, FeatureVector, etc.
│   ├── db.py                   # All DB operations (PostgreSQL via SQLAlchemy)
│   ├── llm_client.py           # LLM abstraction layer
│   ├── llm_config.py           # LLM mode detection (FULL / FALLBACK)
│   ├── auth.py                 # JWT creation + verification
│   ├── document_extractor.py   # PaddleOCR: extract name, Aadhaar, PAN from images
│   ├── dataset_loader.py       # Loads CIBIL mock bureau records from PostgreSQL
│   ├── services/
│   │   └── rag.py              # RAG service — pgvector semantic search over compliance KB
│   │
│   ├── agents/
│   │   ├── credit_risk/
│   │   │   ├── app.py          # FastAPI A2A sub-app (agent card + tasks/send)
│   │   │   ├── agent.py        # LangGraph agent definition
│   │   │   ├── inference.py    # XGBoost model inference + SHAP attribution
│   │   │   ├── train_model.py  # Offline training script (run once)
│   │   │   └── models_artifacts/  # Saved model files (.json, .pkl)
│   │   ├── fraud/
│   │   │   ├── app.py          # FastAPI A2A sub-app
│   │   │   └── agent.py        # LangGraph agent: IsolationForest + rule signals
│   │   ├── compliance/
│   │   │   ├── app.py          # FastAPI A2A sub-app
│   │   │   └── agent.py        # LangGraph agent: RBI rule checks + LLM narrative
│   │   └── portfolio/
│   │       ├── app.py          # FastAPI A2A sub-app
│   │       └── agent.py        # LangGraph agent: portfolio exposure analysis
│   │
│   ├── orchestration/
│   │   ├── crew.py             # CrewAI crew assembly, task definition, kickoff
│   │   ├── document_pipeline.py # Document intake → OCR → normalization + DATA_REQUIRED logic
│   │   ├── a2a_client.py       # HTTP client for sending tasks to A2A endpoints
│   │   └── mcp_tools.py        # Tool wrappers for CrewAI manager agent
│   │
│   ├── verification/
│   │   └── verifier.py         # Pre-agent identity gate (document + bureau check)
│   ├── mock_apis/
│   │   └── portfolio.py        # Mock bank portfolio summary API
│   ├── data/
│   │   ├── compliance_kb_embeddings.json  # Source embeddings (migrated to pgvector)
│   │   ├── uploads/            # Per-application uploaded document images
│   │   ├── fraud_blacklist.json
│   │   ├── macro_config.json
│   │   └── compliance_rules.yaml
│   ├── pdf_data/               # Sample test documents
│   │   ├── iyer_aadhar.png     # Krishna Iyer — Aadhaar
│   │   ├── iyer_pan.png        # Krishna Iyer — PAN
│   │   ├── bank_statement.png  # Bank statement
│   │   ├── salary_slip_iyer.png
│   │   ├── ITR_Iyer.png
│   │   └── adi-data/           # Aditya Mehta document set
│   │       ├── aadhar_adi.png
│   │       ├── pan-adi.png
│   │       ├── bs-adi.png
│   │       └── salary_slip-adi.png
│   ├── scripts/
│   │   ├── setup_pg_db.py           # Populates mock_bureau_records table
│   │   ├── migrate_embeddings_to_pgvector.py  # One-time: JSON → pgvector migration
│   │   ├── test_aditya_mehta.sh     # Interactive test — Aditya Mehta flow
│   │   └── batch_test.sh            # Automated batch of 17 applicants
│   └── requirements.txt
│
├── frontend/
│   ├── src/
│   │   ├── App.tsx
│   │   ├── pages/
│   │   │   ├── LandingPage.tsx
│   │   │   ├── ApplyPage.tsx           # Multi-step form + Aadhaar/PAN OCR upload
│   │   │   ├── TrackPage.tsx           # Status polling by application ID
│   │   │   ├── SuccessPage.tsx
│   │   │   └── officer/
│   │   │       ├── OfficerLoginPage.tsx
│   │   │       ├── OfficerDashboardPage.tsx
│   │   │       ├── OfficerApplicationsPage.tsx
│   │   │       ├── OfficerApplicationDetailPage.tsx  # Full AI report + action panel
│   │   │       ├── OfficerAnalyticsPage.tsx
│   │   │       └── OfficerProfilePage.tsx
│   │   ├── lib/
│   │   │   ├── api.ts           # Typed fetch wrappers for all backend endpoints
│   │   │   ├── masking.ts       # PII masking utilities (maskEmail, maskPhone)
│   │   │   └── types.ts
│   │   └── components/
│   ├── package.json
│   └── vite.config.ts           # Dev server: port 8080, proxies /api → localhost:8000
│
├── pgdump backup/
│   └── backup.dump              # PostgreSQL dump with 60 applications + 101 bureau records
└── logs/
    ├── backend.log
    └── frontend.log
```

---

## Prerequisites

- Python 3.11+
- Node.js 18+
- PostgreSQL 14+ with **pgvector** extension
- Google Gemini API key (for full agentic mode)

---

## Setup

### Backend

```bash
cd backend

python -m venv venv
source venv/bin/activate          # macOS / Linux
# venv\Scripts\activate           # Windows

pip install -r requirements.txt
```

### Frontend

```bash
cd frontend
npm install
```

### Database

PostgreSQL must be running with the `pgvector` extension available. The app auto-creates all tables on first startup via `db.init_db()`.

To restore the full demo dataset (60 applications + 101 mock bureau records):

```bash
pg_restore -U postgres -h localhost -p 5432 -d jatayu \
  --clean --if-exists --no-owner -v \
  "pgdump backup/backup.dump"
```

To migrate compliance embeddings into pgvector (run once):

```bash
cd backend
python scripts/migrate_embeddings_to_pgvector.py
```

---

## Configuration

Create `backend/.env`:

```env
# LLM
GOOGLE_API_KEY=your_gemini_api_key
GEMINI_MODEL=gemini-2.5-flash
LLM_USAGE_MODE=FULL              # FULL | FALLBACK

# Agentic mode
ENABLE_CREWAI_MANAGER=true

# Data paths
DATA_DIR=data
PRELOAD_DATASETS=true

# PostgreSQL
PG_USER=postgres
PG_PASSWORD=postgres
PG_HOST=localhost
PG_PORT=5432
PG_DB=jatayu

# pgvector RAG
USE_PGVECTOR=true
```

> Without a Gemini API key, the system runs in **Direct LangGraph** mode — all four agents still execute and produce full outputs; the CrewAI manager step is skipped.

---

## Running the App

**Backend**
```bash
cd backend
uvicorn main:app --reload --port 8000
```
API: `http://localhost:8000`  
Swagger UI: `http://localhost:8000/docs`

**Frontend**
```bash
cd frontend
npm run dev
```
App: `http://localhost:8080`  
Public: `https://tensor4ce.dev`

---

## Demo Accounts

All accounts have **2FA disabled**. Login at `/officer/login`.

| Role | Username | Password | Dashboard |
|---|---|---|---|
| **Admin** | `admin` | `admin123` | `/admin/dashboard` |
| **Loan Officer** | `officer1` | `password` | `/officer/dashboard` |
| **Senior Officer** | `so1` | `password` | `/senior-officer/dashboard` |

---

## Demo Application Data

### Guaranteed APPROVE — Vivaan Patel (no documents needed)

Submit via form with `document_data` JSON (no image upload required):

| Field | Value |
|---|---|
| Full Name | `Vivaan Patel` |
| Date of Birth | `10/03/1999` |
| Aadhaar Number | `4782 1696 0795` |
| PAN Number | `RRKDN2234M` |
| Gender | `Male` |
| Email | `vivaan@gmail.com` |
| Phone | `9987656887` |
| City | `Thane` |
| State | `Maharashtra` |
| PIN Code | `400601` |
| Employment | `Salaried` |
| Employer | `ABC Corp` |
| Annual Income | `₹3,84,000` |
| Loan Amount | `₹3,00,000` |
| Tenure | `36 months` |
| Purpose | `Personal` |

> Bureau: CIBIL 671, zero DPDs — always gets **AI: APPROVE**

---

### With Document Upload — Aditya Mehta (`backend/pdf_data/adi-data/`)

| Field | Value |
|---|---|
| Full Name | `Aditya Mehta` |
| Date of Birth | `22/11/1990` |
| Aadhaar Number | `7641 2447 0438` |
| PAN Number | `HJZED2376P` |
| Gender | `Male` |
| Email | `aditya.mehta@gmail.com` |
| Phone | `9989989989` |
| City | `Mumbai` |
| State | `Maharashtra` |
| PIN Code | `400069` |
| Employment | `Salaried` |
| Employer | `Meta Solutions Inc` |
| Annual Income | `₹9,50,000` |
| Loan Amount | `₹3,00,000` ← keep ≤ ₹3L to skip DATA_REQUIRED |
| Tenure | `48 months` |
| Purpose | `Home` |

Documents to upload: `aadhar_adi.png`, `pan-adi.png`  
> Bureau: CIBIL 740, clean DPDs — gets **AI: APPROVE**

> **DATA_REQUIRED note:** If loan > ₹3,00,000, the system will pause and request `BANK_STATEMENT` + `SALARY_SLIP`. Upload `bs-adi.png` and `salary_slip-adi.png` via the application tracking page to resume.

---

### With Document Upload — Krishna Iyer (`backend/pdf_data/`)

| Field | Value |
|---|---|
| Full Name | `Krishna Iyer` |
| Aadhaar Number | `7564 5514 3468` |
| PAN Number | `HNORU5381L` |
| Employment | `Salaried` |
| Annual Income | `₹8,40,000` |
| Loan Amount | `₹3,00,000` |

Documents: `iyer_aadhar.png`, `iyer_pan.png`  
Financial docs: `bank_statement.png`, `salary_slip_iyer.png`, `ITR_Iyer.png`

---

## Application Status Lifecycle

```
PENDING → DIL_PROCESSING → AGENTS_RUNNING → DECIDED_PENDING_OFFICER → OFFICER_<DECISION>
                                  │
                                  └──► DATA_REQUIRED  (loan > ₹3L, missing financial docs)
                                            │
                                            └──► (upload docs) → AGENTS_RUNNING → DECIDED_PENDING_OFFICER
```

---

## Key Modules

| File | What it does |
|---|---|
| `main.py` | Entry point. Mounts A2A agent sub-apps, registers routes, runs DB init and data pre-load on startup |
| `dil.py` | Data Intelligence Layer. Transforms raw form input → enriched `ApplicationContext` in 8 stages (bureau lookup, feature engineering, fraud signals, flag generation) |
| `orchestrator.py` | Runs the full pipeline. Calls `run_via_crewai()` if Gemini available, else `run_direct_pipeline()` |
| `orchestration/crew.py` | Assembles the CrewAI crew (manager agent + task), kicks off, parses JSON output |
| `orchestration/document_pipeline.py` | Document intake → OCR → normalization. Evaluates `DATA_REQUIRED` conditions (loan > ₹3L triggers bank statement + salary slip requirement) |
| `agent_adapters.py` | Thin adapters that call each agent and normalise their output for the orchestrator |
| `crew_runner.py` | `build_final_decision()`: reads A2A store, applies decision matrix, returns `FinalDecision` |
| `orchestration/mcp_tools.py` | MCP tools registered on the CrewAI manager: `run_credit_risk_assessment`, `run_fraud_detection`, `run_compliance_check`, `run_portfolio_analysis`, `apply_decision_matrix_tool`, `log_audit_tool` |
| `agents/*/agent.py` | LangGraph `StateGraph` definitions for each specialist agent |
| `agents/*/app.py` | FastAPI sub-apps implementing the A2A protocol for each agent |
| `agents/credit_risk/inference.py` | Loads saved XGBoost model, runs prediction, computes SHAP values |
| `verification/verifier.py` | Runs identity pre-checks before the agent pipeline starts |
| `document_extractor.py` | PaddleOCR wrapper for Aadhaar and PAN images |
| `services/rag.py` | Semantic search over compliance knowledge base using pgvector (384-dim HNSW index) |
| `db.py` | All database operations (save application, save decision, officer action, audit log, queue query) |
| `auth.py` | `create_access_token()` + `get_current_officer()` FastAPI dependency |
| `dataset_loader.py` | Loads mock bureau records from PostgreSQL `mock_bureau_records` table |

---

## API Reference

Base URL: `http://localhost:8000`

### Public

| Method | Path | Description |
|---|---|---|
| `POST` | `/api/apply` | Submit loan application |
| `GET` | `/api/status/{app_id}` | Poll application status |
| `POST` | `/api/extract-documents` | OCR extraction from Aadhaar / PAN image uploads |
| `GET` | `/api/health` | System health (agents, datasets, LLM mode, pgvector status) |

### Officer (Bearer JWT required)

| Method | Path | Description |
|---|---|---|
| `POST` | `/api/officer/login` | Authenticate, receive JWT |
| `GET` | `/api/officer/queue` | Latest applications with AI recommendation |
| `GET` | `/api/officer/decision/{app_id}` | Full agentic report for one application |
| `POST` | `/api/officer/action/{app_id}` | Submit officer decision (APPROVED / REJECTED / ESCALATED / CONDITIONAL) |

### Test

| Method | Path | Description |
|---|---|---|
| `POST` | `/api/test/sample` | Inject a well-qualified test application |
| `POST` | `/api/test/rejected` | Inject a fraudulent test application |

---

## Agent Protocol (A2A)

Each agent sub-app exposes two endpoints:

```
GET  /agents/{name}/.well-known/agent.json   # Agent capability card
POST /agents/{name}/a2a/tasks/send           # Execute agent on an application
```

| Agent | Mount path |
|---|---|
| Credit Risk | `/agents/credit-risk` |
| Fraud Detection | `/agents/fraud` |
| Compliance | `/agents/compliance` |
| Portfolio | `/agents/portfolio` |

Agents read shared input from the `FeatureStore` (keyed by `application_id`) and write their outputs to the in-memory A2A store. The orchestrator reads the A2A store after all agents complete to run the decision matrix.

---

## Database Schema

Tables auto-created by `db.init_db()` on startup. Database: `jatayu`

**`applications`** : one row per submission (`raw_payload` TEXT stores form JSON)  
**`decisions`** : full agent output payload per application (`payload` TEXT)  
**`officer_actions`** : officer approve / reject / escalate / conditional actions  
**`audit_log`** : immutable event log (one row per agent event, tool call, or status change)  
**`mock_bureau_records`** : 101 synthetic CIBIL bureau profiles for identity + credit lookup  
**`compliance_kb_embeddings`** : pgvector table — 60 compliance KB chunks (384-dim, HNSW index)  
**`users`** : officer/admin accounts with JWT auth  
**`auth_challenges`** : OTP challenge records (2FA support, currently disabled for demo)  

---

## Team

**Team Tensor4ce**

| Name |
|---|
| Yash Agrawal |
| Karan Panchal |
| Nesar Wagannawar |
| Krushnali Biradar |
