;; title: read-later-forever-queue
;; version: 1.0.0
;; summary: A blockchain-backed queue for storing and managing "read later" items
;; description: This contract allows users to save URLs, articles, and content they intend to read,
;;              with features for prioritization, categorization, and completion tracking.

;; Constants
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-ITEM-NOT-FOUND (err u101))
(define-constant ERR-INVALID-PRIORITY (err u102))
(define-constant ERR-QUEUE-EMPTY (err u103))
(define-constant ERR-ALREADY-COMPLETED (err u104))
(define-constant ERR-INVALID-URL (err u105))
(define-constant ERR-DUPLICATE-ITEM (err u106))

(define-constant MAX-PRIORITY u5)
(define-constant MAX-URL-LENGTH u500)
(define-constant MAX-TITLE-LENGTH u200)
(define-constant MAX-DESCRIPTION-LENGTH u1000)
(define-constant MAX-CATEGORY-LENGTH u50)

;; Data Variables
(define-data-var next-item-id uint u1)

;; Data Maps
(define-map queue-items
  { item-id: uint }
  {
    owner: principal,
    url: (string-ascii 500),
    title: (string-utf8 200),
    description: (string-utf8 1000),
    category: (string-utf8 50),
    priority: uint,
    created-at: uint,
    completed: bool,
    completed-at: (optional uint)
  }
)

(define-map user-items
  { owner: principal, item-id: uint }
  { active: bool }
)

(define-map user-stats
  { owner: principal }
  {
    total-items: uint,
    completed-items: uint,
    active-items: uint
  }
)

(define-map url-registry
  { owner: principal, url: (string-ascii 500) }
  { item-id: uint }
)

;; Private Functions
(define-private (is-valid-priority (priority uint))
  (and (>= priority u1) (<= priority MAX-PRIORITY))
)

(define-private (increment-item-id)
  (let ((current-id (var-get next-item-id)))
    (var-set next-item-id (+ current-id u1))
    current-id
  )
)

(define-private (get-user-stats-or-default (owner principal))
  (default-to
    { total-items: u0, completed-items: u0, active-items: u0 }
    (map-get? user-stats { owner: owner })
  )
)

(define-private (update-user-stats-on-add (owner principal))
  (let ((current-stats (get-user-stats-or-default owner)))
    (map-set user-stats
      { owner: owner }
      {
        total-items: (+ (get total-items current-stats) u1),
        completed-items: (get completed-items current-stats),
        active-items: (+ (get active-items current-stats) u1)
      }
    )
  )
)

(define-private (update-user-stats-on-complete (owner principal))
  (let ((current-stats (get-user-stats-or-default owner)))
    (map-set user-stats
      { owner: owner }
      {
        total-items: (get total-items current-stats),
        completed-items: (+ (get completed-items current-stats) u1),
        active-items: (- (get active-items current-stats) u1)
      }
    )
  )
)

;; Public Functions
(define-public (add-item (url (string-ascii 500)) (title (string-utf8 200)) (description (string-utf8 1000)) (category (string-utf8 50)) (priority uint))
  (let
    (
      (item-id (increment-item-id))
      (sender tx-sender)
      (url-key { owner: sender, url: url })
    )
    ;; Validate priority
    (asserts! (is-valid-priority priority) ERR-INVALID-PRIORITY)
    ;; Check for duplicate URL
    (asserts! (is-none (map-get? url-registry url-key)) ERR-DUPLICATE-ITEM)
    
    ;; Store the item
    (map-set queue-items
      { item-id: item-id }
      {
        owner: sender,
        url: url,
        title: title,
        description: description,
        category: category,
        priority: priority,
        created-at: stacks-block-height,
        completed: false,
        completed-at: none
      }
    )
    
    ;; Register user ownership
    (map-set user-items
      { owner: sender, item-id: item-id }
      { active: true }
    )
    
    ;; Register URL to prevent duplicates
    (map-set url-registry url-key { item-id: item-id })
    
    ;; Update user statistics
    (update-user-stats-on-add sender)
    
    (ok item-id)
  )
)

(define-public (mark-completed (item-id uint))
  (let
    (
      (item (unwrap! (map-get? queue-items { item-id: item-id }) ERR-ITEM-NOT-FOUND))
      (sender tx-sender)
    )
    ;; Verify ownership
    (asserts! (is-eq (get owner item) sender) ERR-NOT-AUTHORIZED)
    ;; Verify not already completed
    (asserts! (not (get completed item)) ERR-ALREADY-COMPLETED)
    
    ;; Update item as completed
    (map-set queue-items
      { item-id: item-id }
      (merge item { completed: true, completed-at: (some stacks-block-height) })
    )
    
    ;; Mark user item as inactive
    (map-set user-items
      { owner: sender, item-id: item-id }
      { active: false }
    )
    
    ;; Update user statistics
    (update-user-stats-on-complete sender)
    
    (ok true)
  )
)

(define-public (update-priority (item-id uint) (new-priority uint))
  (let
    (
      (item (unwrap! (map-get? queue-items { item-id: item-id }) ERR-ITEM-NOT-FOUND))
      (sender tx-sender)
    )
    ;; Verify ownership
    (asserts! (is-eq (get owner item) sender) ERR-NOT-AUTHORIZED)
    ;; Validate new priority
    (asserts! (is-valid-priority new-priority) ERR-INVALID-PRIORITY)
    
    ;; Update priority
    (map-set queue-items
      { item-id: item-id }
      (merge item { priority: new-priority })
    )
    
    (ok true)
  )
)

(define-public (delete-item (item-id uint))
  (let
    (
      (item (unwrap! (map-get? queue-items { item-id: item-id }) ERR-ITEM-NOT-FOUND))
      (sender tx-sender)
    )
    ;; Verify ownership
    (asserts! (is-eq (get owner item) sender) ERR-NOT-AUTHORIZED)
    
    ;; Delete from url registry
    (map-delete url-registry { owner: sender, url: (get url item) })
    
    ;; Delete user item mapping
    (map-delete user-items { owner: sender, item-id: item-id })
    
    ;; Delete the item
    (map-delete queue-items { item-id: item-id })
    
    ;; Update stats if item was active
    (if (not (get completed item))
      (let ((current-stats (get-user-stats-or-default sender)))
        (map-set user-stats
          { owner: sender }
          {
            total-items: (- (get total-items current-stats) u1),
            completed-items: (get completed-items current-stats),
            active-items: (- (get active-items current-stats) u1)
          }
        )
      )
      (let ((current-stats (get-user-stats-or-default sender)))
        (map-set user-stats
          { owner: sender }
          {
            total-items: (- (get total-items current-stats) u1),
            completed-items: (- (get completed-items current-stats) u1),
            active-items: (get active-items current-stats)
          }
        )
      )
    )
    
    (ok true)
  )
)

;; Read-Only Functions
(define-read-only (get-item (item-id uint))
  (ok (map-get? queue-items { item-id: item-id }))
)

(define-read-only (get-user-statistics (owner principal))
  (ok (get-user-stats-or-default owner))
)

(define-read-only (is-item-owner (item-id uint) (owner principal))
  (match (map-get? queue-items { item-id: item-id })
    item (ok (is-eq (get owner item) owner))
    (ok false)
  )
)

(define-read-only (is-item-completed (item-id uint))
  (match (map-get? queue-items { item-id: item-id })
    item (ok (get completed item))
    ERR-ITEM-NOT-FOUND
  )
)

(define-read-only (get-item-priority (item-id uint))
  (match (map-get? queue-items { item-id: item-id })
    item (ok (get priority item))
    ERR-ITEM-NOT-FOUND
  )
)

(define-read-only (check-url-exists (owner principal) (url (string-ascii 500)))
  (ok (is-some (map-get? url-registry { owner: owner, url: url })))
)

(define-read-only (get-next-id)
  (ok (var-get next-item-id))
)

