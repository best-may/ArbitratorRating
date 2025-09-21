
;; title: ArbitratorRating
;; version: 1.0.0
;; summary: Address reputation system for dispute arbitrator fairness and expertise scoring
;; description: This contract manages ratings and reputation scores for dispute arbitrators,
;;              allowing users to rate arbitrators and calculate fairness and expertise scores.

;; traits
;;

;; token definitions
;;

;; constants
;;
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-OWNER-ONLY (err u100))
(define-constant ERR-NOT-FOUND (err u101))
(define-constant ERR-INVALID-RATING (err u102))
(define-constant ERR-ALREADY-RATED (err u103))
(define-constant ERR-UNAUTHORIZED (err u104))
(define-constant ERR-INVALID-PARAMS (err u105))

;; Rating scale: 1-5 (1 = very poor, 5 = excellent)
(define-constant MIN-RATING u1)
(define-constant MAX-RATING u5)

;; Minimum number of ratings required for a reliable score
(define-constant MIN-RATINGS-FOR-SCORE u3)

;; data vars
;;
(define-data-var contract-active bool true)

;; data maps
;;

;; Store individual ratings for each arbitrator
;; Key: {arbitrator: principal, rater: principal}
;; Value: {fairness-rating: uint, expertise-rating: uint, dispute-id: uint, timestamp: uint}
(define-map arbitrator-ratings
  {arbitrator: principal, rater: principal}
  {fairness-rating: uint, expertise-rating: uint, dispute-id: uint, timestamp: uint}
)

;; Store aggregated rating data for each arbitrator
;; Key: arbitrator principal
;; Value: {total-fairness-score: uint, total-expertise-score: uint, rating-count: uint, active: bool}
(define-map arbitrator-scores
  principal
  {total-fairness-score: uint, total-expertise-score: uint, rating-count: uint, active: bool}
)

;; Store dispute case information
;; Key: dispute-id
;; Value: {arbitrator: principal, case-closed: bool, timestamp: uint}
(define-map dispute-cases
  uint
  {arbitrator: principal, case-closed: bool, timestamp: uint}
)

;; Track which users have rated which disputes (to prevent duplicate ratings)
;; Key: {dispute-id: uint, rater: principal}
;; Value: bool
(define-map dispute-ratings-tracker
  {dispute-id: uint, rater: principal}
  bool
)

;; Store arbitrator registration info
;; Key: arbitrator principal
;; Value: {registered: bool, registration-timestamp: uint}
(define-map arbitrator-registry
  principal
  {registered: bool, registration-timestamp: uint}
)

;; public functions
;;

;; Register as an arbitrator
(define-public (register-arbitrator)
  (let ((caller tx-sender))
    (asserts! (var-get contract-active) ERR-UNAUTHORIZED)
    (map-set arbitrator-registry
      caller
      {registered: true, registration-timestamp: block-height}
    )
    (map-set arbitrator-scores
      caller
      {total-fairness-score: u0, total-expertise-score: u0, rating-count: u0, active: true}
    )
    (ok true)
  )
)

;; Create a new dispute case
(define-public (create-dispute (dispute-id uint) (arbitrator principal))
  (begin
    (asserts! (var-get contract-active) ERR-UNAUTHORIZED)
    (asserts! (is-arbitrator-registered arbitrator) ERR-NOT-FOUND)
    (asserts! (is-none (map-get? dispute-cases dispute-id)) ERR-INVALID-PARAMS)
    (map-set dispute-cases
      dispute-id
      {arbitrator: arbitrator, case-closed: false, timestamp: block-height}
    )
    (ok true)
  )
)

;; Close a dispute case
(define-public (close-dispute (dispute-id uint))
  (let ((dispute-info (unwrap! (map-get? dispute-cases dispute-id) ERR-NOT-FOUND)))
    (asserts! (var-get contract-active) ERR-UNAUTHORIZED)
    (asserts! (or (is-eq tx-sender (get arbitrator dispute-info))
                  (is-eq tx-sender CONTRACT-OWNER)) ERR-UNAUTHORIZED)
    (map-set dispute-cases
      dispute-id
      (merge dispute-info {case-closed: true})
    )
    (ok true)
  )
)

;; Submit a rating for an arbitrator based on a specific dispute
(define-public (submit-rating (dispute-id uint) (fairness-rating uint) (expertise-rating uint))
  (let (
    (caller tx-sender)
    (dispute-info (unwrap! (map-get? dispute-cases dispute-id) ERR-NOT-FOUND))
    (arbitrator (get arbitrator dispute-info))
  )
    (asserts! (var-get contract-active) ERR-UNAUTHORIZED)
    (asserts! (get case-closed dispute-info) ERR-INVALID-PARAMS)
    (asserts! (and (>= fairness-rating MIN-RATING) (<= fairness-rating MAX-RATING)) ERR-INVALID-RATING)
    (asserts! (and (>= expertise-rating MIN-RATING) (<= expertise-rating MAX-RATING)) ERR-INVALID-RATING)
    (asserts! (is-none (map-get? dispute-ratings-tracker {dispute-id: dispute-id, rater: caller})) ERR-ALREADY-RATED)

    ;; Record the rating
    (map-set arbitrator-ratings
      {arbitrator: arbitrator, rater: caller}
      {fairness-rating: fairness-rating, expertise-rating: expertise-rating, dispute-id: dispute-id, timestamp: block-height}
    )

    ;; Mark that this user has rated this dispute
    (map-set dispute-ratings-tracker
      {dispute-id: dispute-id, rater: caller}
      true
    )

    ;; Update aggregated scores
    (update-arbitrator-scores arbitrator fairness-rating expertise-rating)
  )
)

;; Update an existing rating (only if submitting user hasn't rated this specific dispute)
(define-public (update-rating (arbitrator principal) (new-fairness-rating uint) (new-expertise-rating uint))
  (let (
    (caller tx-sender)
    (existing-rating (unwrap! (map-get? arbitrator-ratings {arbitrator: arbitrator, rater: caller}) ERR-NOT-FOUND))
    (old-fairness (get fairness-rating existing-rating))
    (old-expertise (get expertise-rating existing-rating))
  )
    (asserts! (var-get contract-active) ERR-UNAUTHORIZED)
    (asserts! (and (>= new-fairness-rating MIN-RATING) (<= new-fairness-rating MAX-RATING)) ERR-INVALID-RATING)
    (asserts! (and (>= new-expertise-rating MIN-RATING) (<= new-expertise-rating MAX-RATING)) ERR-INVALID-RATING)

    ;; Update the rating
    (map-set arbitrator-ratings
      {arbitrator: arbitrator, rater: caller}
      (merge existing-rating {fairness-rating: new-fairness-rating, expertise-rating: new-expertise-rating, timestamp: block-height})
    )

    ;; Update aggregated scores (subtract old, add new)
    (adjust-arbitrator-scores arbitrator old-fairness old-expertise new-fairness-rating new-expertise-rating)
  )
)

;; Administrative function to deactivate an arbitrator
(define-public (deactivate-arbitrator (arbitrator principal))
  (let ((current-scores (unwrap! (map-get? arbitrator-scores arbitrator) ERR-NOT-FOUND)))
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
    (map-set arbitrator-scores
      arbitrator
      (merge current-scores {active: false})
    )
    (ok true)
  )
)

;; Administrative function to activate an arbitrator
(define-public (activate-arbitrator (arbitrator principal))
  (let ((current-scores (unwrap! (map-get? arbitrator-scores arbitrator) ERR-NOT-FOUND)))
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
    (map-set arbitrator-scores
      arbitrator
      (merge current-scores {active: true})
    )
    (ok true)
  )
)

;; Administrative function to pause/unpause contract
(define-public (set-contract-active (active bool))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
    (var-set contract-active active)
    (ok true)
  )
)

;; read only functions
;;

;; Get arbitrator's overall scores and statistics
(define-read-only (get-arbitrator-scores (arbitrator principal))
  (match (map-get? arbitrator-scores arbitrator)
    scores-data (let (
      (rating-count (get rating-count scores-data))
      (total-fairness (get total-fairness-score scores-data))
      (total-expertise (get total-expertise-score scores-data))
    )
      (if (>= rating-count MIN-RATINGS-FOR-SCORE)
        (ok {
          average-fairness-score: (/ total-fairness rating-count),
          average-expertise-score: (/ total-expertise rating-count),
          total-ratings: rating-count,
          active: (get active scores-data),
          reliable-score: true
        })
        (ok {
          average-fairness-score: u0,
          average-expertise-score: u0,
          total-ratings: rating-count,
          active: (get active scores-data),
          reliable-score: false
        })
      )
    )
    ERR-NOT-FOUND
  )
)

;; Get a specific rating between a rater and arbitrator
(define-read-only (get-rating (arbitrator principal) (rater principal))
  (map-get? arbitrator-ratings {arbitrator: arbitrator, rater: rater})
)

;; Check if an arbitrator is registered
(define-read-only (is-arbitrator-registered (arbitrator principal))
  (match (map-get? arbitrator-registry arbitrator)
    registry-data (get registered registry-data)
    false
  )
)

;; Get dispute case information
(define-read-only (get-dispute-info (dispute-id uint))
  (map-get? dispute-cases dispute-id)
)

;; Check if a user has already rated a specific dispute
(define-read-only (has-rated-dispute (dispute-id uint) (rater principal))
  (default-to false (map-get? dispute-ratings-tracker {dispute-id: dispute-id, rater: rater}))
)

;; Get contract status
(define-read-only (get-contract-info)
  {
    active: (var-get contract-active),
    owner: CONTRACT-OWNER,
    min-rating: MIN-RATING,
    max-rating: MAX-RATING,
    min-ratings-for-score: MIN-RATINGS-FOR-SCORE
  }
)

;; Get arbitrator registration info
(define-read-only (get-arbitrator-registration (arbitrator principal))
  (map-get? arbitrator-registry arbitrator)
)

;; private functions
;;

;; Update arbitrator's aggregated scores when a new rating is submitted
(define-private (update-arbitrator-scores (arbitrator principal) (fairness-rating uint) (expertise-rating uint))
  (let (
    (current-scores (default-to
      {total-fairness-score: u0, total-expertise-score: u0, rating-count: u0, active: true}
      (map-get? arbitrator-scores arbitrator)
    ))
    (new-total-fairness (+ (get total-fairness-score current-scores) fairness-rating))
    (new-total-expertise (+ (get total-expertise-score current-scores) expertise-rating))
    (new-count (+ (get rating-count current-scores) u1))
  )
    (map-set arbitrator-scores
      arbitrator
      {
        total-fairness-score: new-total-fairness,
        total-expertise-score: new-total-expertise,
        rating-count: new-count,
        active: (get active current-scores)
      }
    )
    (ok true)
  )
)

;; Adjust arbitrator scores when a rating is updated
(define-private (adjust-arbitrator-scores (arbitrator principal) (old-fairness uint) (old-expertise uint) (new-fairness uint) (new-expertise uint))
  (let (
    (current-scores (unwrap-panic (map-get? arbitrator-scores arbitrator)))
    (adjusted-fairness (+ (- (get total-fairness-score current-scores) old-fairness) new-fairness))
    (adjusted-expertise (+ (- (get total-expertise-score current-scores) old-expertise) new-expertise))
  )
    (map-set arbitrator-scores
      arbitrator
      (merge current-scores {
        total-fairness-score: adjusted-fairness,
        total-expertise-score: adjusted-expertise
      })
    )
    (ok true)
  )
)
