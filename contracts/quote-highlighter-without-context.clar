;; title: quote-highlighter-without-context
;; version: 1.0.0
;; summary: Minimal quote vault that stores punchlines without their setup
;; description: Add, edit, delete, tag, upvote, and query quotes.

;; ----------------------------------------------------------------------------
;; Constants and errors
;; ----------------------------------------------------------------------------
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-NOT-FOUND      (err u201))
(define-constant ERR-NOT-OWNER      (err u202))
(define-constant ERR-EMPTY-TEXT     (err u203))
(define-constant ERR-TAG-LIMIT      (err u204))

(define-constant MAX-TEXT u280)
(define-constant MAX-TAG-LEN u16)
(define-constant MAX-TAGS u10)
(define-constant MAX-LIST u50)

;; ----------------------------------------------------------------------------
;; Data
;; ----------------------------------------------------------------------------
(define-data-var quote-id-counter uint u0)

(define-map quotes
  { id: uint }
  {
    author: principal,
    text: (string-utf8 280),
    tags: (list 10 (string-ascii 16)),
    score: uint,
    created-at: uint,
    updated-at: uint
  }
)

;; Note: In this minimal version, we omit on-chain inverted indices to keep
;; code simple and safe. Off-chain indexers can build author/tag views.

;; ----------------------------------------------------------------------------
;; Helpers
;; ----------------------------------------------------------------------------
(define-data-var clock uint u0)
(define-private (tick)
  (begin (var-set clock (+ (var-get clock) u1)) (var-get clock))
)

(define-private (is-empty-text (s (string-utf8 280)))
  (is-eq (len s) u0)
)

(define-private (next-id)
  (let ((n (+ (var-get quote-id-counter) u1)))
    (begin
      (var-set quote-id-counter n)
      n
    )
  )
)



;; ----------------------------------------------------------------------------
;; Public functions
;; ----------------------------------------------------------------------------
(define-public (add-quote (text (string-utf8 280)) (tags (list 10 (string-ascii 16))))
  (if (is-empty-text text)
    (err ERR-EMPTY-TEXT)
    (if (> (len tags) u10)
      (err ERR-TAG-LIMIT)
      (let ((id (next-id)) (ts (tick)) (who tx-sender))
        (begin
          (map-set quotes { id: id }
            {
              author: who,
              text: text,
              tags: tags,
              score: u0,
              created-at: ts,
              updated-at: ts
            }
          )
          (ok id)
        )
      )
    )
  )
)

(define-public (edit-quote (id uint) (text (string-utf8 280)) (tags (list 10 (string-ascii 16))))
  (match (map-get? quotes { id: id })
    q
      (if (is-eq (get author q) tx-sender)
        (if (is-empty-text text)
          (err ERR-EMPTY-TEXT)
          (if (> (len tags) u10)
            (err ERR-TAG-LIMIT)
            (begin
              (map-set quotes { id: id }
                {
                  author: (get author q),
                  text: text,
                  tags: tags,
                  score: (get score q),
                  created-at: (get created-at q),
                  updated-at: (tick)
                }
              )
              (ok true)
            )
          )
        )
        (err ERR-NOT-OWNER)
      )
    (err ERR-NOT-FOUND)
  )
)

(define-public (delete-quote (id uint))
  (match (map-get? quotes { id: id })
    q
      (if (is-eq (get author q) tx-sender)
        (begin (map-delete quotes { id: id }) (ok true))
        (err ERR-NOT-OWNER)
      )
    (err ERR-NOT-FOUND)
  )
)

(define-public (upvote (id uint))
  (match (map-get? quotes { id: id })
    q
      (begin
        (map-set quotes { id: id }
          {
            author: (get author q),
            text: (get text q),
            tags: (get tags q),
            score: (+ (get score q) u1),
            created-at: (get created-at q),
updated-at: (tick)
          }
        )
        (ok true)
      )
    (err ERR-NOT-FOUND)
  )
)

;; Given a small set of candidate ids, return the id with the highest score.
(define-read-only (argmax-score (ids (list 50 uint)))
  (if (is-eq (len ids) u0)
    (err ERR-NOT-FOUND)
(ok (fold pick-better ids u0))
  )
)

(define-read-only (get-quote (id uint))
  (match (map-get? quotes { id: id })
    q (ok q)
    (err ERR-NOT-FOUND)
  )
)

(define-read-only (by-author (who principal))
  (ok (list))
)

(define-read-only (by-tag (tag (string-ascii 16)))
  (ok (list))
)

;; ----------------------------------------------------------------------------
;; Private helpers
;; ----------------------------------------------------------------------------
(define-read-only (score-of (id uint))
  (match (map-get? quotes { id: id })
    q (get score q)
    u0
  )
)

(define-read-only (pick-better (best uint) (candidate uint))
  (let ((sb (score-of best)) (sc (score-of candidate)))
    (if (> sc sb) candidate best)
  )
)
