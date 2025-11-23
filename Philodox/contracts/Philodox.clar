;; Philodox - Decentralized Book Publishing Protocol
;; A novel author-reader direct connection platform with serialization mechanics
;; Enables authors to publish chapters incrementally while readers can invest early

;; ============================================================================
;; CONSTANTS & ERROR CODES
;; ============================================================================

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-BOOK-NOT-FOUND (err u101))
(define-constant ERR-CHAPTER-NOT-FOUND (err u102))
(define-constant ERR-INSUFFICIENT-PAYMENT (err u103))
(define-constant ERR-ALREADY-PURCHASED (err u104))
(define-constant ERR-INVALID-PARAMETERS (err u105))
(define-constant ERR-BOOK-COMPLETED (err u106))
(define-constant ERR-CHAPTER-LOCKED (err u107))
(define-constant ERR-PATRON-EXISTS (err u108))
(define-constant ERR-INVALID-TIER (err u109))
(define-constant ERR-WITHDRAWAL-FAILED (err u110))
(define-constant ERR-ROYALTY-SPLIT-ERROR (err u111))

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Platform fee (2% in basis points)
(define-constant PLATFORM-FEE-BPS u200)
(define-constant BASIS-POINTS u10000)

;; Patron tiers with different benefits
(define-constant TIER-BRONZE u1)
(define-constant TIER-SILVER u2)
(define-constant TIER-GOLD u3)

;; Time locks
(define-constant EARLY-ACCESS-BLOCKS u144) ;; ~24 hours for patrons

;; ============================================================================
;; DATA VARIABLES
;; ============================================================================

(define-data-var book-nonce uint u0)
(define-data-var chapter-nonce uint u0)
(define-data-var platform-treasury principal CONTRACT-OWNER)

;; ============================================================================
;; DATA MAPS
;; ============================================================================

;; Book metadata and state
(define-map books
  { book-id: uint }
  {
    author: principal,
    title: (string-ascii 100),
    description: (string-utf8 500),
    cover-uri: (string-ascii 256),
    genre: (string-ascii 50),
    total-chapters: uint,
    completed-chapters: uint,
    is-completed: bool,
    base-chapter-price: uint,
    total-revenue: uint,
    patron-count: uint,
    created-at: uint
  }
)

;; Chapter data
(define-map chapters
  { book-id: uint, chapter-number: uint }
  {
    title: (string-ascii 100),
    content-hash: (string-ascii 64), ;; IPFS hash or similar
    word-count: uint,
    price: uint,
    published-at: uint,
    revenue: uint,
    purchase-count: uint
  }
)

;; Reader purchases - tracks individual chapter ownership
(define-map chapter-purchases
  { reader: principal, book-id: uint, chapter-number: uint }
  { purchased-at: uint, price-paid: uint }
)

;; Book-level purchases - full book access
(define-map book-purchases
  { reader: principal, book-id: uint }
  { purchased-at: uint, price-paid: uint }
)

;; Patron system - early supporters get benefits
(define-map patrons
  { reader: principal, book-id: uint }
  {
    tier: uint,
    joined-at: uint,
    total-contributed: uint,
    discount-percentage: uint
  }
)

;; Author profiles
(define-map author-profiles
  { author: principal }
  {
    display-name: (string-ascii 50),
    bio: (string-utf8 500),
    total-books: uint,
    total-revenue: uint,
    verified: bool
  }
)

;; Revenue splits for co-authors
(define-map co-author-splits
  { book-id: uint, co-author: principal }
  { split-percentage: uint }
)

;; ============================================================================
;; READ-ONLY FUNCTIONS
;; ============================================================================

;; Get book details
(define-read-only (get-book (book-id uint))
  (map-get? books { book-id: book-id })
)

;; Get chapter details
(define-read-only (get-chapter (book-id uint) (chapter-number uint))
  (map-get? chapters { book-id: book-id, chapter-number: chapter-number })
)

;; Check if reader has access to chapter
(define-read-only (has-chapter-access (reader principal) (book-id uint) (chapter-number uint))
  (or 
    ;; Has full book access
    (is-some (map-get? book-purchases { reader: reader, book-id: book-id }))
    ;; Has individual chapter access
    (is-some (map-get? chapter-purchases { 
      reader: reader, 
      book-id: book-id, 
      chapter-number: chapter-number 
    }))
  )
)

;; Get patron status
(define-read-only (get-patron-status (reader principal) (book-id uint))
  (map-get? patrons { reader: reader, book-id: book-id })
)

;; Calculate effective price with patron discount
(define-read-only (calculate-effective-price (base-price uint) (discount-percentage uint))
  (let (
    (discount-amount (/ (* base-price discount-percentage) u100))
  )
    (- base-price discount-amount)
  )
)

;; Get author profile
(define-read-only (get-author-profile (author principal))
  (map-get? author-profiles { author: author })
)

;; Check if chapter is in early access period
(define-read-only (is-chapter-early-access (book-id uint) (chapter-number uint))
  (match (get-chapter book-id chapter-number)
    chapter-data 
      (let ((blocks-since-publish (- stacks-block-height (get published-at chapter-data))))
        (< blocks-since-publish EARLY-ACCESS-BLOCKS)
      )
    false
  )
)

;; Get book statistics
(define-read-only (get-book-stats (book-id uint))
  (match (get-book book-id)
    book-data
      (ok {
        total-chapters: (get total-chapters book-data),
        completed-chapters: (get completed-chapters book-data),
        total-revenue: (get total-revenue book-data),
        patron-count: (get patron-count book-data),
        is-completed: (get is-completed book-data)
      })
    ERR-BOOK-NOT-FOUND
  )
)

;; ============================================================================
;; PRIVATE FUNCTIONS
;; ============================================================================

;; Calculate platform fee
(define-private (calculate-platform-fee (amount uint))
  (/ (* amount PLATFORM-FEE-BPS) BASIS-POINTS)
)

;; Distribute revenue with platform fee
(define-private (distribute-revenue (author principal) (amount uint))
  (let (
    (platform-fee (calculate-platform-fee amount))
    (author-revenue (- amount platform-fee))
  )
    (begin
      ;; Transfer platform fee
      (try! (stx-transfer? platform-fee tx-sender (var-get platform-treasury)))
      ;; Transfer author revenue
      (try! (stx-transfer? author-revenue tx-sender author))
      (ok author-revenue)
    )
  )
)

;; Update author profile revenue
(define-private (update-author-revenue (author principal) (amount uint))
  (match (get-author-profile author)
    profile
      (map-set author-profiles
        { author: author }
        (merge profile { total-revenue: (+ (get total-revenue profile) amount) })
      )
    true ;; Profile doesn't exist, skip update
  )
)

;; ============================================================================
;; PUBLIC FUNCTIONS - AUTHOR OPERATIONS
;; ============================================================================

;; Create author profile
(define-public (create-author-profile (display-name (string-ascii 50)) (bio (string-utf8 500)))
  (let ((author tx-sender))
    (asserts! (is-none (get-author-profile author)) ERR-INVALID-PARAMETERS)
    (ok (map-set author-profiles
      { author: author }
      {
        display-name: display-name,
        bio: bio,
        total-books: u0,
        total-revenue: u0,
        verified: false
      }
    ))
  )
)

;; Create new book
(define-public (create-book 
  (title (string-ascii 100))
  (description (string-utf8 500))
  (cover-uri (string-ascii 256))
  (genre (string-ascii 50))
  (total-chapters uint)
  (base-chapter-price uint)
)
  (let (
    (book-id (+ (var-get book-nonce) u1))
    (author tx-sender)
  )
    (asserts! (> total-chapters u0) ERR-INVALID-PARAMETERS)
    (asserts! (> base-chapter-price u0) ERR-INVALID-PARAMETERS)
    
    (map-set books
      { book-id: book-id }
      {
        author: author,
        title: title,
        description: description,
        cover-uri: cover-uri,
        genre: genre,
        total-chapters: total-chapters,
        completed-chapters: u0,
        is-completed: false,
        base-chapter-price: base-chapter-price,
        total-revenue: u0,
        patron-count: u0,
        created-at: stacks-block-height
      }
    )
    
    ;; Update author profile
    (match (get-author-profile author)
      profile
        (map-set author-profiles
          { author: author }
          (merge profile { total-books: (+ (get total-books profile) u1) })
        )
      true
    )
    
    (var-set book-nonce book-id)
    (ok book-id)
  )
)

;; Publish new chapter
(define-public (publish-chapter
  (book-id uint)
  (chapter-number uint)
  (title (string-ascii 100))
  (content-hash (string-ascii 64))
  (word-count uint)
)
  (let (
    (book-data (unwrap! (get-book book-id) ERR-BOOK-NOT-FOUND))
    (author (get author book-data))
  )
    (asserts! (is-eq tx-sender author) ERR-NOT-AUTHORIZED)
    (asserts! (not (get is-completed book-data)) ERR-BOOK-COMPLETED)
    (asserts! (<= chapter-number (get total-chapters book-data)) ERR-INVALID-PARAMETERS)
    (asserts! (is-none (get-chapter book-id chapter-number)) ERR-INVALID-PARAMETERS)
    
    (map-set chapters
      { book-id: book-id, chapter-number: chapter-number }
      {
        title: title,
        content-hash: content-hash,
        word-count: word-count,
        price: (get base-chapter-price book-data),
        published-at: stacks-block-height,
        revenue: u0,
        purchase-count: u0
      }
    )
    
    ;; Update book completed chapters
    (let ((new-completed (+ (get completed-chapters book-data) u1)))
      (map-set books
        { book-id: book-id }
        (merge book-data { 
          completed-chapters: new-completed,
          is-completed: (is-eq new-completed (get total-chapters book-data))
        })
      )
    )
    
    (ok true)
  )
)

;; Add co-author with revenue split
(define-public (add-co-author (book-id uint) (co-author principal) (split-percentage uint))
  (let (
    (book-data (unwrap! (get-book book-id) ERR-BOOK-NOT-FOUND))
  )
    (asserts! (is-eq tx-sender (get author book-data)) ERR-NOT-AUTHORIZED)
    (asserts! (<= split-percentage u100) ERR-INVALID-PARAMETERS)
    
    (ok (map-set co-author-splits
      { book-id: book-id, co-author: co-author }
      { split-percentage: split-percentage }
    ))
  )
)

;; ============================================================================
;; PUBLIC FUNCTIONS - READER OPERATIONS
;; ============================================================================

;; Purchase individual chapter
(define-public (purchase-chapter (book-id uint) (chapter-number uint))
  (let (
    (book-data (unwrap! (get-book book-id) ERR-BOOK-NOT-FOUND))
    (chapter-data (unwrap! (get-chapter book-id chapter-number) ERR-CHAPTER-NOT-FOUND))
    (reader tx-sender)
    (patron-status (get-patron-status reader book-id))
    (base-price (get price chapter-data))
    (effective-price (match patron-status
      patron-data (calculate-effective-price base-price (get discount-percentage patron-data))
      base-price
    ))
  )
    ;; Check if already purchased
    (asserts! (not (has-chapter-access reader book-id chapter-number)) ERR-ALREADY-PURCHASED)
    
    ;; Check early access restrictions
    (if (is-chapter-early-access book-id chapter-number)
      (asserts! (is-some patron-status) ERR-CHAPTER-LOCKED)
      true
    )
    
    ;; Process payment
    (try! (distribute-revenue (get author book-data) effective-price))
    
    ;; Record purchase
    (map-set chapter-purchases
      { reader: reader, book-id: book-id, chapter-number: chapter-number }
      { purchased-at: stacks-block-height, price-paid: effective-price }
    )
    
    ;; Update chapter statistics
    (map-set chapters
      { book-id: book-id, chapter-number: chapter-number }
      (merge chapter-data {
        revenue: (+ (get revenue chapter-data) effective-price),
        purchase-count: (+ (get purchase-count chapter-data) u1)
      })
    )
    
    ;; Update book revenue
    (map-set books
      { book-id: book-id }
      (merge book-data {
        total-revenue: (+ (get total-revenue book-data) effective-price)
      })
    )
    
    ;; Update author revenue
    (update-author-revenue (get author book-data) effective-price)
    
    (ok true)
  )
)

;; Purchase full book (all current and future chapters)
(define-public (purchase-book (book-id uint))
  (let (
    (book-data (unwrap! (get-book book-id) ERR-BOOK-NOT-FOUND))
    (reader tx-sender)
    (patron-status (get-patron-status reader book-id))
    (base-price (* (get base-chapter-price book-data) (get total-chapters book-data)))
    ;; 20% discount for full book purchase
    (discounted-price (- base-price (/ (* base-price u20) u100)))
    (effective-price (match patron-status
      patron-data (calculate-effective-price discounted-price (get discount-percentage patron-data))
      discounted-price
    ))
  )
    ;; Check if already purchased
    (asserts! (is-none (map-get? book-purchases { reader: reader, book-id: book-id })) 
              ERR-ALREADY-PURCHASED)
    
    ;; Process payment
    (try! (distribute-revenue (get author book-data) effective-price))
    
    ;; Record purchase
    (map-set book-purchases
      { reader: reader, book-id: book-id }
      { purchased-at: stacks-block-height, price-paid: effective-price }
    )
    
    ;; Update book revenue
    (map-set books
      { book-id: book-id }
      (merge book-data {
        total-revenue: (+ (get total-revenue book-data) effective-price)
      })
    )
    
    ;; Update author revenue
    (update-author-revenue (get author book-data) effective-price)
    
    (ok true)
  )
)

;; Become a patron (early supporter)
(define-public (become-patron (book-id uint) (tier uint) (contribution uint))
  (let (
    (book-data (unwrap! (get-book book-id) ERR-BOOK-NOT-FOUND))
    (reader tx-sender)
    (discount (if (is-eq tier TIER-BRONZE) u10
                (if (is-eq tier TIER-SILVER) u15
                  (if (is-eq tier TIER-GOLD) u25 u0))))
  )
    (asserts! (is-none (get-patron-status reader book-id)) ERR-PATRON-EXISTS)
    (asserts! (> discount u0) ERR-INVALID-TIER)
    
    ;; Process contribution
    (try! (distribute-revenue (get author book-data) contribution))
    
    ;; Register patron
    (map-set patrons
      { reader: reader, book-id: book-id }
      {
        tier: tier,
        joined-at: stacks-block-height,
        total-contributed: contribution,
        discount-percentage: discount
      }
    )
    
    ;; Update book patron count
    (map-set books
      { book-id: book-id }
      (merge book-data {
        patron-count: (+ (get patron-count book-data) u1),
        total-revenue: (+ (get total-revenue book-data) contribution)
      })
    )
    
    ;; Update author revenue
    (update-author-revenue (get author book-data) contribution)
    
    (ok true)
  )
)

;; ============================================================================
;; ADMIN FUNCTIONS
;; ============================================================================

;; Update platform treasury
(define-public (set-platform-treasury (new-treasury principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (ok (var-set platform-treasury new-treasury))
  )
)

;; Verify author (admin only)
(define-public (verify-author (author principal))
  (let (
    (profile (unwrap! (get-author-profile author) ERR-NOT-AUTHORIZED))
  )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (ok (map-set author-profiles
      { author: author }
      (merge profile { verified: true })
    ))
  )
)

;; ============================================================================
;; CONTRACT INITIALIZATION
;; ============================================================================

;; Initialize contract variables
(begin
  (var-set book-nonce u0)
  (var-set chapter-nonce u0)
)