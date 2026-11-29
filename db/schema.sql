CREATE DATABASE IF NOT EXISTS pantry_planner CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE pantry_planner;

-- ---------------------------------------------------------------------------
-- Households, accounts and diners
-- ---------------------------------------------------------------------------

CREATE TABLE households (
    household_id INT AUTO_INCREMENT PRIMARY KEY,
    weekly_budget_ils DECIMAL(8,2) NOT NULL,
    track_macros BOOLEAN NOT NULL DEFAULT TRUE,
    kosher_mode BOOLEAN NOT NULL DEFAULT FALSE,
    kosher_wait_hours TINYINT NOT NULL DEFAULT 6,          -- hours between a meat meal and a dairy meal
    available_appliances JSON NOT NULL,                    -- tag list, e.g. ["stove", "oven"]
    cooking_effort_styles JSON NOT NULL,                   -- tag list
    designated_cooking_days JSON NOT NULL,                 -- e.g. ["Sun", "Wed"]
    selected_plan_days JSON NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Login accounts. A household can have more than one user.
CREATE TABLE users (
    user_id INT AUTO_INCREMENT PRIMARY KEY,
    household_id INT NOT NULL,
    email VARCHAR(255) NOT NULL UNIQUE,
    password_hash VARCHAR(255) NOT NULL,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (household_id) REFERENCES households(household_id) ON DELETE CASCADE
);

CREATE TABLE diners (
    diner_id INT AUTO_INCREMENT PRIMARY KEY,
    household_id INT NOT NULL,
    full_name VARCHAR(80) NOT NULL,
    goal_mode ENUM('Bulk', 'Cut', 'Maintain') NOT NULL DEFAULT 'Maintain',
    weight_kg DECIMAL(5,1) NOT NULL,
    height_cm SMALLINT NULL,                               -- needed for BMI
    daily_calories_target INT NOT NULL,
    daily_protein_target_g INT NOT NULL,
    daily_supplements JSON NOT NULL,
    FOREIGN KEY (household_id) REFERENCES households(household_id) ON DELETE CASCADE
);

-- ---------------------------------------------------------------------------
-- Ingredient and recipe catalog
-- ---------------------------------------------------------------------------

CREATE TABLE ingredients (
    ingredient_id INT AUTO_INCREMENT PRIMARY KEY,
    name_he VARCHAR(120) NOT NULL,
    category VARCHAR(60) NOT NULL,
    kosher_type ENUM('Meat', 'Dairy', 'Parve') NOT NULL DEFAULT 'Parve',
    substitution_group VARCHAR(50),
    kcal_per_100g DECIMAL(6,2) NOT NULL,
    protein_per_100g DECIMAL(6,2) NOT NULL,
    is_packaged BOOLEAN NOT NULL DEFAULT TRUE,             -- packaged goods are bought in whole packages
    package_weight_g DECIMAL(8,1),
    estimated_price_ils DECIMAL(7,2) NOT NULL
);

-- Ingredients a diner does not eat (replaces the old excluded_ingredient_ids JSON column,
-- so every exclusion is a real foreign key). Allergies are hard constraints, dislikes are soft.
CREATE TABLE diner_exclusions (
    diner_id INT NOT NULL,
    ingredient_id INT NOT NULL,
    exclusion_type ENUM('Allergy', 'Dislike') NOT NULL DEFAULT 'Allergy',
    PRIMARY KEY (diner_id, ingredient_id),
    FOREIGN KEY (diner_id) REFERENCES diners(diner_id) ON DELETE CASCADE,
    FOREIGN KEY (ingredient_id) REFERENCES ingredients(ingredient_id) ON DELETE CASCADE
);

CREATE TABLE recipes (
    recipe_id INT AUTO_INCREMENT PRIMARY KEY,
    title_he VARCHAR(120) NOT NULL,
    meal_type ENUM('Breakfast', 'Lunch', 'Dinner', 'Snack') NOT NULL,
    prep_time_minutes INT NOT NULL,
    kosher_type ENUM('Meat', 'Dairy', 'Parve') NOT NULL DEFAULT 'Parve',
    is_single_item BOOLEAN NOT NULL DEFAULT FALSE,
    required_appliances JSON NOT NULL,
    cooking_style_tags JSON NOT NULL,
    instructions_text TEXT
);

CREATE TABLE recipe_ingredients (
    recipe_id INT NOT NULL,
    ingredient_id INT NOT NULL,
    required_grams DECIMAL(7,1) NOT NULL,
    is_substitutable BOOLEAN NOT NULL DEFAULT TRUE,
    PRIMARY KEY (recipe_id, ingredient_id),
    FOREIGN KEY (recipe_id) REFERENCES recipes(recipe_id) ON DELETE CASCADE,
    FOREIGN KEY (ingredient_id) REFERENCES ingredients(ingredient_id) ON DELETE RESTRICT
);

CREATE TABLE pantry_inventory (
    pantry_id INT AUTO_INCREMENT PRIMARY KEY,
    household_id INT NOT NULL,
    ingredient_id INT NOT NULL,
    quantity_grams DECIMAL(8,1) NOT NULL,
    expiration_date DATE NULL,
    is_recurring_staple BOOLEAN NOT NULL DEFAULT FALSE,
    FOREIGN KEY (household_id) REFERENCES households(household_id) ON DELETE CASCADE,
    -- RESTRICT like the other ingredient references: an ingredient in someone's pantry can't silently disappear
    FOREIGN KEY (ingredient_id) REFERENCES ingredients(ingredient_id) ON DELETE RESTRICT
);

-- ---------------------------------------------------------------------------
-- Generated plans
-- ---------------------------------------------------------------------------

CREATE TABLE meal_plans (
    plan_id INT AUTO_INCREMENT PRIMARY KEY,
    household_id INT NOT NULL,
    start_date DATE NOT NULL,
    selected_days_count INT NOT NULL,
    total_estimated_cost_ils DECIMAL(8,2) NOT NULL,
    optimization_status ENUM('Optimal', 'Feasible') NOT NULL DEFAULT 'Optimal',
    FOREIGN KEY (household_id) REFERENCES households(household_id) ON DELETE CASCADE
);

-- One meal (a recipe) at a given day and meal type. Who eats how much is in slot_portions.
CREATE TABLE meal_slots (
    slot_id INT AUTO_INCREMENT PRIMARY KEY,
    plan_id INT NOT NULL,
    recipe_id INT NOT NULL,
    leftover_source_slot_id INT NULL,                      -- set when this meal is leftovers of an earlier slot
    day_name VARCHAR(20) NOT NULL,
    meal_type ENUM('Breakfast', 'Lunch', 'Dinner', 'Snack') NOT NULL,
    UNIQUE (plan_id, day_name, meal_type),
    FOREIGN KEY (plan_id) REFERENCES meal_plans(plan_id) ON DELETE CASCADE,
    FOREIGN KEY (recipe_id) REFERENCES recipes(recipe_id) ON DELETE RESTRICT,
    FOREIGN KEY (leftover_source_slot_id) REFERENCES meal_slots(slot_id) ON DELETE SET NULL
);

-- Each diner's portion of a meal: separate macro targets per diner, and per-diner intake tracking.
CREATE TABLE slot_portions (
    slot_id INT NOT NULL,
    diner_id INT NOT NULL,
    portion_multiplier DECIMAL(4,2) NOT NULL DEFAULT 1.00,
    is_eaten BOOLEAN NOT NULL DEFAULT FALSE,
    PRIMARY KEY (slot_id, diner_id),
    FOREIGN KEY (slot_id) REFERENCES meal_slots(slot_id) ON DELETE CASCADE,
    FOREIGN KEY (diner_id) REFERENCES diners(diner_id) ON DELETE CASCADE
);

-- An ingredient of a planned meal replaced by an equivalent one (e.g. from the pantry).
-- The shopping list is recalculated from these substitutions.
CREATE TABLE slot_substitutions (
    slot_id INT NOT NULL,
    original_ingredient_id INT NOT NULL,
    substitute_ingredient_id INT NOT NULL,
    PRIMARY KEY (slot_id, original_ingredient_id),
    FOREIGN KEY (slot_id) REFERENCES meal_slots(slot_id) ON DELETE CASCADE,
    FOREIGN KEY (original_ingredient_id) REFERENCES ingredients(ingredient_id) ON DELETE RESTRICT,
    FOREIGN KEY (substitute_ingredient_id) REFERENCES ingredients(ingredient_id) ON DELETE RESTRICT
);

CREATE TABLE shopping_items (
    shopping_item_id INT AUTO_INCREMENT PRIMARY KEY,
    plan_id INT NOT NULL,
    ingredient_id INT NOT NULL,
    packages_to_buy INT NULL,                              -- for packaged goods
    grams_to_buy DECIMAL(8,1) NULL,                        -- for produce / deli bought by weight
    estimated_cost_ils DECIMAL(7,2) NOT NULL,
    is_checked BOOLEAN NOT NULL DEFAULT FALSE,
    UNIQUE (plan_id, ingredient_id),
    -- exactly one of the two quantities must be set
    CHECK ((packages_to_buy IS NULL) <> (grams_to_buy IS NULL)),
    FOREIGN KEY (plan_id) REFERENCES meal_plans(plan_id) ON DELETE CASCADE,
    FOREIGN KEY (ingredient_id) REFERENCES ingredients(ingredient_id) ON DELETE RESTRICT
);

-- ---------------------------------------------------------------------------
-- Daily tracking
-- ---------------------------------------------------------------------------

-- Off-plan snacks and beverages. Planned meals are tracked by slot_portions.is_eaten.
CREATE TABLE intake_logs (
    log_id INT AUTO_INCREMENT PRIMARY KEY,
    diner_id INT NOT NULL,
    log_date DATE NOT NULL,
    item_name VARCHAR(120) NOT NULL,
    calories INT NOT NULL,
    protein_g DECIMAL(5,1) NOT NULL DEFAULT 0,
    logged_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (diner_id) REFERENCES diners(diner_id) ON DELETE CASCADE
);
