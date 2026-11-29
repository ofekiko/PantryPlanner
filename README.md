# PantryPlanner 🥗🛒

**Constraint-Driven Multi-Day Meal Planning & Grocery Optimization Engine**

> 🚧 **Work in progress.** The architecture, API contract, and database schema are done. The backend and data ingestion are being built now; the MILP solver and the frontend are next. See [Project Roadmap](#project-roadmap--current-status).
PantryPlanner is a full-stack web application for automating household meal planning and grocery list generation. Instead of static recipe browsing, it uses **Mixed-Integer Linear Programming (MILP)** to build multi-day meal plans. The plans are tailored to each diner's calorie and protein targets, to the pantry inventory already at home (near-expiration items first), to the kitchen appliances available, to kosher rules, and to a weekly budget.

---

## Planned Engineering Highlights

* **Mathematical Optimization (MILP):** Meal selection, portion scaling, and batch-cooked leftovers are formulated as one constrained optimization problem (**PuLP / SciPy**). The goal is to hit macro targets while minimizing food waste and supermarket spend.
* **Inventory-First & Expiration Priority:** Use existing pantry ingredients before adding shopping items, and prefer ingredients approaching their expiration date.
* **Realistic Supermarket Rounding:** Packaged goods are rounded up to whole store packages (using Open Food Facts metadata). Deli and produce items are bought by weight (grams).
* **Household & Dietary Constraints:** Multi-diner households with separate macro goals, allergies and dislikes, kosher separation rules, available kitchen appliances, and custom cooking vs. leftover days.
* **Hebrew RTL Interface:** A step-by-step right-to-left user workflow.

---

## System Design

### Component Architecture
![System Architecture](docs/Architecture_diagram.png)

### Database Schema (ERD)
![Entity Relationship Diagram](docs/ERD_diagram.png)

---

## Tech Stack

* **Backend & REST API:** Python 3.13, FastAPI, Pydantic
* **Optimization Solver:** PuLP, SciPy (MILP)
* **Database:** MySQL 8.0 (relational schema with JSON constraint columns)
* **Frontend:** React, JavaScript, HTML, CSS (RTL layout)
* **External Data Sources:** Israeli Ministry of Health (MoH) Nutrition Database, Open Food Facts API

---

## Repository Structure

```
backend/
  app/main.py                  FastAPI app and request/response models (API contract)
  tests/test_api_contract.py   Contract tests for the API
  requirements.txt
db/
  schema.sql                   MySQL schema
  seed_sample.sql              Sample data
docs/                          Architecture and ERD diagrams
frontend/                      React RTL client (early stage)
```

## Running Locally (current state)

```bash
cd backend
pip install -r requirements.txt
uvicorn app.main:app --reload      # interactive API docs at http://localhost:8000/docs
pytest                              # run the API contract tests
```

---

## Project Roadmap & Current Status

- [x] **System Architecture & Specification:** Component architecture, API contract design, and RTL UI wireframes.
- [x] **Relational Database Design:** Normalized MySQL schema supporting multi-diner profiles, pantry inventory, batch leftovers, and materialized shopping lists.
- [ ] **Backend & Data Ingestion (In Progress):** FastAPI endpoints and ETL pipeline for Israeli MoH nutrition data.
- [ ] **MILP Optimization Engine:** Solver implementation for budget, macro, and expiration constraints.
- [ ] **Frontend Integration:** Connecting the React RTL interface to the REST API.
- [ ] **UI Screenshots:** Added to this README once the frontend is connected.
