;; title: context-switch-cooldown
;; version: 1.0.0
;; summary: Enforces intentional cooldown periods between context switches to promote focus
;; description: This contract implements a cooldown mechanism that prevents rapid context switching,
;;              encouraging users to maintain focus and build productive work sessions.

;; Constants
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-COOLDOWN-ACTIVE (err u201))
(define-constant ERR-NO-ACTIVE-SESSION (err u202))
(define-constant ERR-INVALID-DURATION (err u203))
(define-constant ERR-SESSION-NOT-FOUND (err u204))
(define-constant ERR-ALREADY-IN-SESSION (err u205))
(define-constant ERR-INVALID-OVERRIDE (err u206))

(define-constant MIN-COOLDOWN-BLOCKS u10)     ;; ~10 minutes (1 block ~ 10 sec)
(define-constant MAX-COOLDOWN-BLOCKS u360)    ;; ~60 minutes
(define-constant DEFAULT-COOLDOWN-BLOCKS u180) ;; ~30 minutes
(define-constant STREAK-THRESHOLD u3)          ;; Number of successful sessions to build a streak
(define-constant MAX-OVERRIDE-REASON-LENGTH u500)

;; Data Variables
(define-data-var total-sessions uint u0)
(define-data-var total-overrides uint u0)

;; Data Maps
(define-map user-cooldown-state
  { user: principal }
  {
    in-cooldown: bool,
    cooldown-started-at: uint,
    cooldown-duration: uint,
    last-switch-block: uint,
    cooldown-ends-at: uint
  }
)

(define-map user-preferences
  { user: principal }
  {
    custom-cooldown-duration: uint,
    auto-cooldown-enabled: bool,
    strict-mode: bool
  }
)

(define-map user-statistics
  { user: principal }
  {
    total-sessions: uint,
    completed-sessions: uint,
    total-overrides: uint,
    current-streak: uint,
    longest-streak: uint,
    total-focus-blocks: uint
  }
)

(define-map session-history
  { user: principal, session-id: uint }
  {
    started-at: uint,
    ended-at: (optional uint),
    duration-blocks: uint,
    completed: bool,
    overridden: bool
  }
)

(define-map override-log
  { user: principal, override-id: uint }
  {
    timestamp: uint,
    reason: (string-utf8 500),
    cooldown-remaining: uint
  }
)

(define-map user-session-counter
  { user: principal }
  { count: uint }
)

(define-map user-override-counter
  { user: principal }
  { count: uint }
)

;; Private Functions
(define-private (is-valid-cooldown-duration (duration uint))
  (and (>= duration MIN-COOLDOWN-BLOCKS) (<= duration MAX-COOLDOWN-BLOCKS))
)

(define-private (get-user-cooldown-duration (user principal))
  (match (map-get? user-preferences { user: user })
    prefs (get custom-cooldown-duration prefs)
    DEFAULT-COOLDOWN-BLOCKS
  )
)

(define-private (get-user-stats-or-default (user principal))
  (default-to
    {
      total-sessions: u0,
      completed-sessions: u0,
      total-overrides: u0,
      current-streak: u0,
      longest-streak: u0,
      total-focus-blocks: u0
    }
    (map-get? user-statistics { user: user })
  )
)

(define-private (increment-session-counter (user principal))
  (let
    (
      (current-count (default-to { count: u0 } (map-get? user-session-counter { user: user })))
      (new-count (+ (get count current-count) u1))
    )
    (map-set user-session-counter { user: user } { count: new-count })
    new-count
  )
)

(define-private (increment-override-counter (user principal))
  (let
    (
      (current-count (default-to { count: u0 } (map-get? user-override-counter { user: user })))
      (new-count (+ (get count current-count) u1))
    )
    (map-set user-override-counter { user: user } { count: new-count })
    new-count
  )
)

(define-private (update-streak (user principal) (completed bool))
  (let
    (
      (stats (get-user-stats-or-default user))
      (current-streak (get current-streak stats))
      (new-streak (if completed (+ current-streak u1) u0))
      (longest-streak (get longest-streak stats))
      (new-longest (if (> new-streak longest-streak) new-streak longest-streak))
    )
    (map-set user-statistics
      { user: user }
      (merge stats {
        current-streak: new-streak,
        longest-streak: new-longest
      })
    )
  )
)

;; Public Functions
(define-public (start-cooldown (duration uint))
  (let
    (
      (user tx-sender)
      (current-state (map-get? user-cooldown-state { user: user }))
    )
    ;; Validate duration
    (asserts! (is-valid-cooldown-duration duration) ERR-INVALID-DURATION)
    
    ;; Check if already in cooldown
    (match current-state
      state (asserts! (not (get in-cooldown state)) ERR-ALREADY-IN-SESSION)
      true
    )
    
    ;; Create cooldown state
    (map-set user-cooldown-state
      { user: user }
      {
        in-cooldown: true,
        cooldown-started-at: stacks-block-height,
        cooldown-duration: duration,
        last-switch-block: stacks-block-height,
        cooldown-ends-at: (+ stacks-block-height duration)
      }
    )
    
    ;; Increment session counter and create history entry
    (let ((session-id (increment-session-counter user)))
      (map-set session-history
        { user: user, session-id: session-id }
        {
          started-at: stacks-block-height,
          ended-at: none,
          duration-blocks: duration,
          completed: false,
          overridden: false
        }
      )
    )
    
    ;; Update global counter
    (var-set total-sessions (+ (var-get total-sessions) u1))
    
    ;; Update user statistics
    (let ((stats (get-user-stats-or-default user)))
      (map-set user-statistics
        { user: user }
        (merge stats { total-sessions: (+ (get total-sessions stats) u1) })
      )
    )
    
    (ok true)
  )
)

(define-public (complete-cooldown)
  (let
    (
      (user tx-sender)
      (state (unwrap! (map-get? user-cooldown-state { user: user }) ERR-NO-ACTIVE-SESSION))
      (session-count (get count (default-to { count: u0 } (map-get? user-session-counter { user: user }))))
    )
    ;; Verify cooldown is active
    (asserts! (get in-cooldown state) ERR-NO-ACTIVE-SESSION)
    
    ;; Verify cooldown period has passed
    (asserts! (>= stacks-block-height (get cooldown-ends-at state)) ERR-COOLDOWN-ACTIVE)
    
    ;; Calculate actual focus time
    (let
      (
        (focus-duration (- stacks-block-height (get cooldown-started-at state)))
        (stats (get-user-stats-or-default user))
      )
      ;; Update cooldown state
      (map-set user-cooldown-state
        { user: user }
        (merge state { in-cooldown: false })
      )
      
      ;; Mark session as completed
      (map-set session-history
        { user: user, session-id: session-count }
        {
          started-at: (get cooldown-started-at state),
          ended-at: (some stacks-block-height),
          duration-blocks: focus-duration,
          completed: true,
          overridden: false
        }
      )
      
      ;; Update statistics
      (map-set user-statistics
        { user: user }
        (merge stats {
          completed-sessions: (+ (get completed-sessions stats) u1),
          total-focus-blocks: (+ (get total-focus-blocks stats) focus-duration)
        })
      )
      
      ;; Update streak
      (update-streak user true)
      
      (ok true)
    )
  )
)

(define-public (override-cooldown (reason (string-utf8 500)))
  (let
    (
      (user tx-sender)
      (state (unwrap! (map-get? user-cooldown-state { user: user }) ERR-NO-ACTIVE-SESSION))
      (prefs (map-get? user-preferences { user: user }))
      (session-count (get count (default-to { count: u0 } (map-get? user-session-counter { user: user }))))
      (override-id (increment-override-counter user))
    )
    ;; Verify cooldown is active
    (asserts! (get in-cooldown state) ERR-NO-ACTIVE-SESSION)
    
    ;; Check if strict mode prevents overrides
    (match prefs
      settings (asserts! (not (get strict-mode settings)) ERR-INVALID-OVERRIDE)
      true
    )
    
    ;; Calculate remaining cooldown
    (let
      (
        (cooldown-remaining (- (get cooldown-ends-at state) stacks-block-height))
        (stats (get-user-stats-or-default user))
      )
      ;; Log the override
      (map-set override-log
        { user: user, override-id: override-id }
        {
          timestamp: stacks-block-height,
          reason: reason,
          cooldown-remaining: cooldown-remaining
        }
      )
      
      ;; Update cooldown state
      (map-set user-cooldown-state
        { user: user }
        (merge state { in-cooldown: false })
      )
      
      ;; Mark session as overridden
      (map-set session-history
        { user: user, session-id: session-count }
        {
          started-at: (get cooldown-started-at state),
          ended-at: (some stacks-block-height),
          duration-blocks: (- stacks-block-height (get cooldown-started-at state)),
          completed: false,
          overridden: true
        }
      )
      
      ;; Update statistics
      (map-set user-statistics
        { user: user }
        (merge stats { total-overrides: (+ (get total-overrides stats) u1) })
      )
      
      ;; Reset streak
      (update-streak user false)
      
      ;; Update global counter
      (var-set total-overrides (+ (var-get total-overrides) u1))
      
      (ok true)
    )
  )
)

(define-public (set-custom-cooldown (duration uint))
  (let ((user tx-sender))
    ;; Validate duration
    (asserts! (is-valid-cooldown-duration duration) ERR-INVALID-DURATION)
    
    ;; Update or create preferences
    (match (map-get? user-preferences { user: user })
      prefs (map-set user-preferences { user: user } (merge prefs { custom-cooldown-duration: duration }))
      (map-set user-preferences { user: user } {
        custom-cooldown-duration: duration,
        auto-cooldown-enabled: false,
        strict-mode: false
      })
    )
    
    (ok true)
  )
)

(define-public (toggle-strict-mode)
  (let
    (
      (user tx-sender)
      (prefs (map-get? user-preferences { user: user }))
    )
    (match prefs
      settings (map-set user-preferences { user: user } (merge settings { strict-mode: (not (get strict-mode settings)) }))
      (map-set user-preferences { user: user } {
        custom-cooldown-duration: DEFAULT-COOLDOWN-BLOCKS,
        auto-cooldown-enabled: false,
        strict-mode: true
      })
    )
    (ok true)
  )
)

;; Read-Only Functions
(define-read-only (get-cooldown-state (user principal))
  (ok (map-get? user-cooldown-state { user: user }))
)

(define-read-only (is-in-cooldown (user principal))
  (match (map-get? user-cooldown-state { user: user })
    state (ok (get in-cooldown state))
    (ok false)
  )
)

(define-read-only (get-remaining-blocks (user principal))
  (match (map-get? user-cooldown-state { user: user })
    state
      (if (get in-cooldown state)
        (let ((remaining (- (get cooldown-ends-at state) stacks-block-height)))
          (ok (if (> remaining u0) remaining u0))
        )
        (ok u0)
      )
    (ok u0)
  )
)

(define-read-only (get-user-stats (user principal))
  (ok (get-user-stats-or-default user))
)

(define-read-only (get-user-prefs (user principal))
  (ok (map-get? user-preferences { user: user }))
)

(define-read-only (get-session (user principal) (session-id uint))
  (ok (map-get? session-history { user: user, session-id: session-id }))
)

(define-read-only (get-override (user principal) (override-id uint))
  (ok (map-get? override-log { user: user, override-id: override-id }))
)

(define-read-only (get-global-stats)
  (ok {
    total-sessions: (var-get total-sessions),
    total-overrides: (var-get total-overrides)
  })
)

