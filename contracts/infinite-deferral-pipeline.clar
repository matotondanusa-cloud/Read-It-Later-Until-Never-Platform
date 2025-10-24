;; title: infinite-deferral-pipeline
;; version: 1.0.0
;; summary: Per-user reading queue with endless deferral mechanics
;; description: Add items, defer them to tomorrow, mark as read, and query basics.

;; ----------------------------------------------------------------------------
;; Constants and errors
;; ----------------------------------------------------------------------------
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-NOT-FOUND      (err u101))
(define-constant ERR-ALREADY-DONE   (err u102))
(define-constant ERR-NOT-OWNER      (err u103))
(define-constant ERR-EMPTY-TITLE    (err u104))

(define-constant MAX-TITLE-LEN u64)
(define-constant MAX-NOTE-LEN u128)
(define-constant MAX-BATCH u20)

;; used by admin-batch-defer to carry the target owner into fold
(define-data-var batch-owner principal tx-sender)

;; ----------------------------------------------------------------------------
;; Data
;; ----------------------------------------------------------------------------
;; Admin can run batch utilities. Defaults to the contract deployer.
(define-data-var admin principal tx-sender)

;; Next id counter per user
(define-map counters { owner: principal } { next: uint })

;; Items keyed by (owner,id)
(define-map items
  { owner: principal, id: uint }
  {
    title: (string-ascii 64),
    note: (optional (string-utf8 128)),
    due: uint,                    ;; a simple day index or counter
    completed: bool,
    created-at: uint,
    updated-at: uint
  }
)

;; Completion index (audit)
(define-map completions
  { owner: principal, id: uint }
  {
    when: uint
  }
)

;; ----------------------------------------------------------------------------
;; Helpers
;; ----------------------------------------------------------------------------

(define-read-only (get-next-id (who principal))
  (default-to u0 (get next (map-get? counters { owner: who })))
)

(define-private (set-next-id (who principal) (nid uint))
  (begin
    (map-set counters { owner: who } { next: nid })
    (ok nid)
  )
)

(define-data-var clock uint u0)
(define-private (tick)
  (begin (var-set clock (+ (var-get clock) u1)) (var-get clock))
)

(define-private (mk-key (who principal) (id uint))
  { owner: who, id: id }
)

(define-private (assert-owner (who principal) (id uint))
  (match (map-get? items (mk-key who id))
    item (ok true)
    (err ERR-NOT-FOUND)
  )
)

(define-private (is-empty-title (s (string-ascii 64)))
  (is-eq (len s) u0)
)

;; ----------------------------------------------------------------------------
;; Public functions
;; ----------------------------------------------------------------------------
;; Add a new item for tx-sender. Returns new id.
(define-public (add-item (title (string-ascii 64)) (note (optional (string-utf8 128))) (due uint))
  (begin
    (if (is-empty-title title)
      (err ERR-EMPTY-TITLE)
      (let
        (
          (who tx-sender)
          (curr (get-next-id tx-sender))
          (new-id (+ curr u1))
          (ts (tick))
        )
        (begin
          (map-set items (mk-key who new-id)
            {
              title: title,
              note: note,
              due: due,
              completed: false,
              created-at: ts,
              updated-at: ts
            }
          )
          (unwrap-panic (set-next-id who new-id))
          (ok new-id)
        )
      )
    )
  )
)

;; Defer an existing item by +1 day-equivalent.
(define-public (defer-to-tomorrow (id uint))
  (let ((who tx-sender))
    (match (map-get? items (mk-key who id))
      item
        (if (get completed item)
          (err ERR-ALREADY-DONE)
          (let ((new-due (+ (get due item) u1)))
            (begin
              (map-set items (mk-key who id)
                {
                  title: (get title item),
                  note: (get note item),
                  due: new-due,
                  completed: false,
                  created-at: (get created-at item),
updated-at: (tick)
                }
              )
              (ok true)
            )
          )
        )
      (err ERR-NOT-FOUND)
    )
  )
)

;; Mark an item as read (completed)
(define-public (mark-read (id uint))
  (let ((who tx-sender))
    (match (map-get? items (mk-key who id))
      item
        (if (get completed item)
          (err ERR-ALREADY-DONE)
          (begin
            (map-set items (mk-key who id)
              {
                title: (get title item),
                note: (get note item),
                due: (get due item),
                completed: true,
                created-at: (get created-at item),
updated-at: (tick)
              }
            )
(map-set completions (mk-key who id) { when: (tick) })
            (ok true)
          )
        )
      (err ERR-NOT-FOUND)
    )
  )
)

;; Delete an item (only if you own it). Allowed even if completed.
(define-public (delete-item (id uint))
  (let ((who tx-sender))
    (match (map-get? items (mk-key who id))
      item
        (begin
          (map-delete items (mk-key who id))
          (ok true)
        )
      (err ERR-NOT-FOUND)
    )
  )
)

;; Admin-only: batch defer a list of ids for a specific owner (max MAX-BATCH ids).
(define-public (admin-batch-defer (owner principal) (ids (list 20 uint)))
  (if (not (is-eq tx-sender (var-get admin)))
    (err ERR-NOT-AUTHORIZED)
    (begin
      (var-set batch-owner owner)
      ;; fold over ids and count successful deferrals
      (ok (fold defer-one ids u0))
    )
  )
)

;; ----------------------------------------------------------------------------
;; Read-only functions
;; ----------------------------------------------------------------------------
(define-read-only (get-item (owner principal) (id uint))
  (match (map-get? items (mk-key owner id))
    item (ok item)
    (err ERR-NOT-FOUND)
  )
)

(define-read-only (is-completed (owner principal) (id uint))
  (match (map-get? items (mk-key owner id))
    item (ok (get completed item))
    (err ERR-NOT-FOUND)
  )
)

(define-read-only (get-completion (owner principal) (id uint))
  (match (map-get? completions (mk-key owner id))
    rec (ok rec)
    (err ERR-NOT-FOUND)
  )
)

(define-read-only (pending-count (owner principal))
  ;; returns next-id; clients can probe ids [1..next-id]
  (ok (get-next-id owner))
)

;; ----------------------------------------------------------------------------
;; Private helpers
;; ----------------------------------------------------------------------------
(define-private (defer-one (acc uint) (id uint))
  (let ((owner (var-get batch-owner)))
    (match (map-get? items (mk-key owner id))
      item
        (if (get completed item)
          acc
          (begin
            (map-set items (mk-key owner id)
              {
                title: (get title item),
                note: (get note item),
                due: (+ (get due item) u1),
                completed: false,
                created-at: (get created-at item),
updated-at: (tick)
              }
            )
            (+ acc u1)
          )
        )
      acc
    )
  )
)
