;; title: meal-planner
;; version: 1.0.0
;; summary: Smart contract for managing meal recipes and generating automated shopping lists
;; description: Handles meal recipes, ingredient management, meal planning, and shopping list generation for smart grocery management

;; constants
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-invalid-input (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-quantity (err u104))
(define-constant err-invalid-servings (err u105))
(define-constant err-too-many-ingredients (err u106))
(define-constant err-meal-plan-full (err u107))
(define-constant err-unauthorized (err u108))

;; data vars
(define-data-var contract-owner principal tx-sender)
(define-data-var recipe-id-nonce uint u0)
(define-data-var meal-plan-id-nonce uint u0)
(define-data-var shopping-list-id-nonce uint u0)

;; data maps
(define-map recipes
  { recipe-id: uint }
  {
    name: (string-ascii 100),
    description: (string-ascii 300),
    servings: uint,
    prep-time: uint,
    cook-time: uint,
    difficulty: uint,
    cuisine-type: (string-ascii 50),
    creator: principal,
    created-at: uint,
    is-favorite: bool
  }
)

(define-map recipe-ingredients
  { recipe-id: uint, ingredient-name: (string-ascii 50) }
  {
    quantity: uint,
    unit: (string-ascii 20),
    category: (string-ascii 30),
    is-essential: bool,
    notes: (string-ascii 100)
  }
)

(define-map meal-plans
  { meal-plan-id: uint }
  {
    name: (string-ascii 100),
    owner: principal,
    start-date: uint,
    end-date: uint,
    total-meals: uint,
    created-at: uint,
    is-active: bool
  }
)

(define-map meal-plan-entries
  { meal-plan-id: uint, day: uint, meal-type: (string-ascii 20) }
  {
    recipe-id: uint,
    servings-needed: uint,
    scheduled-time: uint,
    notes: (string-ascii 100)
  }
)

(define-map shopping-lists
  { shopping-list-id: uint }
  {
    name: (string-ascii 100),
    owner: principal,
    meal-plan-id: uint,
    total-items: uint,
    created-at: uint,
    is-completed: bool
  }
)

(define-map shopping-list-items
  { shopping-list-id: uint, ingredient-name: (string-ascii 50) }
  {
    total-quantity: uint,
    unit: (string-ascii 20),
    category: (string-ascii 30),
    estimated-cost: uint,
    is-purchased: bool,
    notes: (string-ascii 100)
  }
)

(define-map user-preferences
  { user: principal }
  {
    dietary-restrictions: (list 5 (string-ascii 30)),
    preferred-cuisines: (list 5 (string-ascii 30)),
    cooking-skill: uint,
    household-size: uint,
    budget-range: uint
  }
)

(define-map recipe-stats
  { recipe-id: uint }
  {
    times-cooked: uint,
    times-planned: uint,
    average-rating: uint,
    last-cooked: uint
  }
)

;; public functions
(define-public (create-recipe 
    (name (string-ascii 100))
    (description (string-ascii 300))
    (servings uint)
    (prep-time uint)
    (cook-time uint)
    (difficulty uint)
    (cuisine-type (string-ascii 50))
  )
  (let
    (
      (recipe-id (+ (var-get recipe-id-nonce) u1))
    )
    (asserts! (> (len name) u0) err-invalid-input)
    (asserts! (and (>= servings u1) (<= servings u20)) err-invalid-servings)
    (asserts! (and (>= difficulty u1) (<= difficulty u5)) err-invalid-input)
    (asserts! (> (len cuisine-type) u0) err-invalid-input)
    
    (map-set recipes
      { recipe-id: recipe-id }
      {
        name: name,
        description: description,
        servings: servings,
        prep-time: prep-time,
        cook-time: cook-time,
        difficulty: difficulty,
        cuisine-type: cuisine-type,
        creator: tx-sender,
        created-at: stacks-block-height,
        is-favorite: false
      }
    )
    
    (map-set recipe-stats
      { recipe-id: recipe-id }
      {
        times-cooked: u0,
        times-planned: u0,
        average-rating: u0,
        last-cooked: u0
      }
    )
    
    (var-set recipe-id-nonce recipe-id)
    (ok recipe-id)
  )
)

(define-public (add-ingredient-to-recipe 
    (recipe-id uint)
    (ingredient-name (string-ascii 50))
    (quantity uint)
    (unit (string-ascii 20))
    (category (string-ascii 30))
    (is-essential bool)
    (notes (string-ascii 100))
  )
  (let
    (
      (recipe-data (unwrap! (map-get? recipes { recipe-id: recipe-id }) err-not-found))
      (existing-ingredient (map-get? recipe-ingredients { recipe-id: recipe-id, ingredient-name: ingredient-name }))
    )
    (asserts! (is-eq (get creator recipe-data) tx-sender) err-unauthorized)
    (asserts! (is-none existing-ingredient) err-already-exists)
    (asserts! (> quantity u0) err-invalid-quantity)
    (asserts! (> (len ingredient-name) u0) err-invalid-input)
    (asserts! (> (len unit) u0) err-invalid-input)
    
    (map-set recipe-ingredients
      { recipe-id: recipe-id, ingredient-name: ingredient-name }
      {
        quantity: quantity,
        unit: unit,
        category: category,
        is-essential: is-essential,
        notes: notes
      }
    )
    (ok true)
  )
)

(define-public (create-meal-plan 
    (name (string-ascii 100))
    (start-date uint)
    (end-date uint)
  )
  (let
    (
      (meal-plan-id (+ (var-get meal-plan-id-nonce) u1))
    )
    (asserts! (> (len name) u0) err-invalid-input)
    (asserts! (>= end-date start-date) err-invalid-input)
    (asserts! (<= (- end-date start-date) u30) err-invalid-input) ;; Max 30 days
    
    (map-set meal-plans
      { meal-plan-id: meal-plan-id }
      {
        name: name,
        owner: tx-sender,
        start-date: start-date,
        end-date: end-date,
        total-meals: u0,
        created-at: stacks-block-height,
        is-active: true
      }
    )
    
    (var-set meal-plan-id-nonce meal-plan-id)
    (ok meal-plan-id)
  )
)

(define-public (add-meal-to-plan 
    (meal-plan-id uint)
    (day uint)
    (meal-type (string-ascii 20))
    (recipe-id uint)
    (servings-needed uint)
    (scheduled-time uint)
    (notes (string-ascii 100))
  )
  (let
    (
      (meal-plan-data (unwrap! (map-get? meal-plans { meal-plan-id: meal-plan-id }) err-not-found))
      (recipe-data (unwrap! (map-get? recipes { recipe-id: recipe-id }) err-not-found))
      (existing-meal (map-get? meal-plan-entries { meal-plan-id: meal-plan-id, day: day, meal-type: meal-type }))
      (current-stats (default-to { times-cooked: u0, times-planned: u0, average-rating: u0, last-cooked: u0 }
                                 (map-get? recipe-stats { recipe-id: recipe-id })))
    )
    (asserts! (is-eq (get owner meal-plan-data) tx-sender) err-unauthorized)
    (asserts! (is-none existing-meal) err-already-exists)
    (asserts! (and (>= day (get start-date meal-plan-data)) (<= day (get end-date meal-plan-data))) err-invalid-input)
    (asserts! (> servings-needed u0) err-invalid-servings)
    
    (map-set meal-plan-entries
      { meal-plan-id: meal-plan-id, day: day, meal-type: meal-type }
      {
        recipe-id: recipe-id,
        servings-needed: servings-needed,
        scheduled-time: scheduled-time,
        notes: notes
      }
    )
    
    (map-set meal-plans
      { meal-plan-id: meal-plan-id }
      (merge meal-plan-data { total-meals: (+ (get total-meals meal-plan-data) u1) })
    )
    
    (map-set recipe-stats
      { recipe-id: recipe-id }
      (merge current-stats { times-planned: (+ (get times-planned current-stats) u1) })
    )
    
    (ok true)
  )
)

(define-public (generate-shopping-list (meal-plan-id uint) (list-name (string-ascii 100)))
  (let
    (
      (meal-plan-data (unwrap! (map-get? meal-plans { meal-plan-id: meal-plan-id }) err-not-found))
      (shopping-list-id (+ (var-get shopping-list-id-nonce) u1))
    )
    (asserts! (is-eq (get owner meal-plan-data) tx-sender) err-unauthorized)
    (asserts! (> (len list-name) u0) err-invalid-input)
    
    (map-set shopping-lists
      { shopping-list-id: shopping-list-id }
      {
        name: list-name,
        owner: tx-sender,
        meal-plan-id: meal-plan-id,
        total-items: u0,
        created-at: stacks-block-height,
        is-completed: false
      }
    )
    
    (var-set shopping-list-id-nonce shopping-list-id)
    (ok shopping-list-id)
  )
)

(define-public (add-item-to-shopping-list 
    (shopping-list-id uint)
    (ingredient-name (string-ascii 50))
    (total-quantity uint)
    (unit (string-ascii 20))
    (category (string-ascii 30))
    (estimated-cost uint)
    (notes (string-ascii 100))
  )
  (let
    (
      (shopping-list-data (unwrap! (map-get? shopping-lists { shopping-list-id: shopping-list-id }) err-not-found))
      (existing-item (map-get? shopping-list-items { shopping-list-id: shopping-list-id, ingredient-name: ingredient-name }))
    )
    (asserts! (is-eq (get owner shopping-list-data) tx-sender) err-unauthorized)
    (asserts! (> total-quantity u0) err-invalid-quantity)
    (asserts! (> (len ingredient-name) u0) err-invalid-input)
    
    (if (is-some existing-item)
        ;; Update existing item quantity
        (let ((current-item (unwrap-panic existing-item)))
          (map-set shopping-list-items
            { shopping-list-id: shopping-list-id, ingredient-name: ingredient-name }
            (merge current-item { total-quantity: (+ (get total-quantity current-item) total-quantity) })
          )
        )
        ;; Add new item
        (begin
          (map-set shopping-list-items
            { shopping-list-id: shopping-list-id, ingredient-name: ingredient-name }
            {
              total-quantity: total-quantity,
              unit: unit,
              category: category,
              estimated-cost: estimated-cost,
              is-purchased: false,
              notes: notes
            }
          )
          (map-set shopping-lists
            { shopping-list-id: shopping-list-id }
            (merge shopping-list-data { total-items: (+ (get total-items shopping-list-data) u1) })
          )
        )
    )
    (ok true)
  )
)

(define-public (mark-item-purchased (shopping-list-id uint) (ingredient-name (string-ascii 50)) (purchased bool))
  (let
    (
      (shopping-list-data (unwrap! (map-get? shopping-lists { shopping-list-id: shopping-list-id }) err-not-found))
      (item-data (unwrap! (map-get? shopping-list-items { shopping-list-id: shopping-list-id, ingredient-name: ingredient-name }) err-not-found))
    )
    (asserts! (is-eq (get owner shopping-list-data) tx-sender) err-unauthorized)
    
    (map-set shopping-list-items
      { shopping-list-id: shopping-list-id, ingredient-name: ingredient-name }
      (merge item-data { is-purchased: purchased })
    )
    (ok true)
  )
)

(define-public (toggle-recipe-favorite (recipe-id uint))
  (let
    (
      (recipe-data (unwrap! (map-get? recipes { recipe-id: recipe-id }) err-not-found))
    )
    (asserts! (is-eq (get creator recipe-data) tx-sender) err-unauthorized)
    
    (map-set recipes
      { recipe-id: recipe-id }
      (merge recipe-data { is-favorite: (not (get is-favorite recipe-data)) })
    )
    (ok (not (get is-favorite recipe-data)))
  )
)

;; read only functions
(define-read-only (get-recipe (recipe-id uint))
  (map-get? recipes { recipe-id: recipe-id })
)

(define-read-only (get-recipe-ingredient (recipe-id uint) (ingredient-name (string-ascii 50)))
  (map-get? recipe-ingredients { recipe-id: recipe-id, ingredient-name: ingredient-name })
)

(define-read-only (get-meal-plan (meal-plan-id uint))
  (map-get? meal-plans { meal-plan-id: meal-plan-id })
)

(define-read-only (get-meal-plan-entry (meal-plan-id uint) (day uint) (meal-type (string-ascii 20)))
  (map-get? meal-plan-entries { meal-plan-id: meal-plan-id, day: day, meal-type: meal-type })
)

(define-read-only (get-shopping-list (shopping-list-id uint))
  (map-get? shopping-lists { shopping-list-id: shopping-list-id })
)

(define-read-only (get-shopping-list-item (shopping-list-id uint) (ingredient-name (string-ascii 50)))
  (map-get? shopping-list-items { shopping-list-id: shopping-list-id, ingredient-name: ingredient-name })
)

(define-read-only (get-recipe-stats (recipe-id uint))
  (default-to { times-cooked: u0, times-planned: u0, average-rating: u0, last-cooked: u0 }
             (map-get? recipe-stats { recipe-id: recipe-id }))
)

(define-read-only (get-current-recipe-id)
  (var-get recipe-id-nonce)
)

(define-read-only (get-current-meal-plan-id)
  (var-get meal-plan-id-nonce)
)

(define-read-only (get-current-shopping-list-id)
  (var-get shopping-list-id-nonce)
)

(define-read-only (calculate-recipe-total-time (recipe-id uint))
  (let
    (
      (recipe-data (unwrap! (map-get? recipes { recipe-id: recipe-id }) (err u0)))
    )
    (ok (+ (get prep-time recipe-data) (get cook-time recipe-data)))
  )
)

