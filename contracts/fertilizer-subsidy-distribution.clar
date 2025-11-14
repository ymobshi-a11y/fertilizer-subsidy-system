;; Fertilizer Subsidy Distribution System
;; A government-managed system for direct fertilizer subsidy distribution to verified farmers

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-farmer-not-found (err u102))
(define-constant err-farmer-not-verified (err u103))
(define-constant err-already-registered (err u104))
(define-constant err-invalid-land-size (err u105))
(define-constant err-subsidy-not-found (err u106))
(define-constant err-already-claimed (err u107))
(define-constant err-insufficient-balance (err u108))
(define-constant err-round-not-active (err u109))
(define-constant err-invalid-amount (err u110))
(define-constant err-farmer-already-verified (err u111))
(define-constant err-invalid-round (err u112))

;; Data Variables
(define-data-var next-farmer-id uint u1)
(define-data-var next-round-id uint u1)
(define-data-var total-subsidies-distributed uint u0)
(define-data-var total-farmers-registered uint u0)
(define-data-var total-farmers-verified uint u0)
(define-data-var contract-balance uint u0)

;; Data Maps

;; Store authorized government verifiers
(define-map authorized-verifiers principal bool)

;; Store farmer registration details
(define-map farmers
  principal
  {
    farmer-id: uint,
    name: (string-ascii 100),
    land-size-hectares: uint,
    crop-type: (string-ascii 50),
    location: (string-ascii 100),
    verified: bool,
    registration-block: uint,
    verification-block: uint,
    total-subsidies-received: uint
  }
)

;; Map farmer-id to principal for reverse lookup
(define-map farmer-id-to-principal uint principal)

;; Store distribution rounds
(define-map distribution-rounds
  uint
  {
    round-name: (string-ascii 100),
    total-budget: uint,
    distributed-amount: uint,
    start-block: uint,
    end-block: uint,
    active: bool,
    farmers-benefited: uint
  }
)

;; Store individual subsidy allocations
(define-map subsidy-allocations
  { round-id: uint, farmer-id: uint }
  {
    allocated-amount: uint,
    claimed: bool,
    claim-block: uint,
    allocation-block: uint
  }
)

;; Track subsidy history for each farmer
(define-map farmer-subsidy-history
  { farmer-id: uint, round-id: uint }
  {
    amount: uint,
    claimed-at-block: uint,
    subsidy-type: (string-ascii 100)
  }
)

;; Initialize contract owner as authorized verifier
(map-set authorized-verifiers contract-owner true)

;; Read-only functions

(define-read-only (get-farmer-info (farmer principal))
  (ok (map-get? farmers farmer))
)

(define-read-only (get-farmer-by-id (farmer-id uint))
  (match (map-get? farmer-id-to-principal farmer-id)
    farmer-principal (ok (map-get? farmers farmer-principal))
    (err err-farmer-not-found)
  )
)

(define-read-only (is-farmer-verified (farmer principal))
  (match (map-get? farmers farmer)
    farmer-data (ok (get verified farmer-data))
    (err err-farmer-not-found)
  )
)

(define-read-only (is-authorized-verifier (verifier principal))
  (ok (default-to false (map-get? authorized-verifiers verifier)))
)

(define-read-only (get-distribution-round (round-id uint))
  (ok (map-get? distribution-rounds round-id))
)

(define-read-only (get-subsidy-allocation (round-id uint) (farmer-id uint))
  (ok (map-get? subsidy-allocations { round-id: round-id, farmer-id: farmer-id }))
)

(define-read-only (get-farmer-subsidy-history (farmer-id uint) (round-id uint))
  (ok (map-get? farmer-subsidy-history { farmer-id: farmer-id, round-id: round-id }))
)

(define-read-only (get-contract-stats)
  (ok {
    total-farmers-registered: (var-get total-farmers-registered),
    total-farmers-verified: (var-get total-farmers-verified),
    total-subsidies-distributed: (var-get total-subsidies-distributed),
    contract-balance: (var-get contract-balance),
    next-round-id: (var-get next-round-id)
  })
)

(define-read-only (get-next-farmer-id)
  (ok (var-get next-farmer-id))
)

(define-read-only (get-next-round-id)
  (ok (var-get next-round-id))
)

(define-read-only (calculate-subsidy-amount (land-size uint) (base-rate uint))
  (ok (* land-size base-rate))
)

;; Public functions

;; Administrative functions

(define-public (add-authorized-verifier (verifier principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-verifiers verifier true))
  )
)

(define-public (remove-authorized-verifier (verifier principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-delete authorized-verifiers verifier))
  )
)

(define-public (create-distribution-round 
    (round-name (string-ascii 100)) 
    (total-budget uint) 
    (duration-blocks uint))
  (let
    (
      (current-round-id (var-get next-round-id))
      (current-block stacks-block-height)
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> total-budget u0) err-invalid-amount)
    (asserts! (> duration-blocks u0) err-invalid-amount)
    
    (map-set distribution-rounds current-round-id {
      round-name: round-name,
      total-budget: total-budget,
      distributed-amount: u0,
      start-block: current-block,
      end-block: (+ current-block duration-blocks),
      active: true,
      farmers-benefited: u0
    })
    
    (var-set next-round-id (+ current-round-id u1))
    (ok current-round-id)
  )
)

(define-public (close-distribution-round (round-id uint))
  (let
    (
      (round-data (unwrap! (map-get? distribution-rounds round-id) err-invalid-round))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (get active round-data) err-round-not-active)
    
    (ok (map-set distribution-rounds round-id 
      (merge round-data { active: false })
    ))
  )
)

(define-public (deposit-funds (amount uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> amount u0) err-invalid-amount)
    (var-set contract-balance (+ (var-get contract-balance) amount))
    (ok amount)
  )
)

;; Farmer registration and verification

(define-public (register-farmer 
    (name (string-ascii 100))
    (land-size-hectares uint)
    (crop-type (string-ascii 50))
    (location (string-ascii 100)))
  (let
    (
      (current-farmer-id (var-get next-farmer-id))
    )
    (asserts! (is-none (map-get? farmers tx-sender)) err-already-registered)
    (asserts! (> land-size-hectares u0) err-invalid-land-size)
    
    (map-set farmers tx-sender {
      farmer-id: current-farmer-id,
      name: name,
      land-size-hectares: land-size-hectares,
      crop-type: crop-type,
      location: location,
      verified: false,
      registration-block: stacks-block-height,
      verification-block: u0,
      total-subsidies-received: u0
    })
    
    (map-set farmer-id-to-principal current-farmer-id tx-sender)
    (var-set next-farmer-id (+ current-farmer-id u1))
    (var-set total-farmers-registered (+ (var-get total-farmers-registered) u1))
    
    (ok current-farmer-id)
  )
)

(define-public (verify-farmer (farmer principal))
  (let
    (
      (farmer-data (unwrap! (map-get? farmers farmer) err-farmer-not-found))
    )
    (asserts! (default-to false (map-get? authorized-verifiers tx-sender)) err-not-authorized)
    (asserts! (not (get verified farmer-data)) err-farmer-already-verified)
    
    (map-set farmers farmer 
      (merge farmer-data { 
        verified: true,
        verification-block: stacks-block-height
      })
    )
    
    (var-set total-farmers-verified (+ (var-get total-farmers-verified) u1))
    (ok true)
  )
)

(define-public (update-farmer-info
    (land-size-hectares uint)
    (crop-type (string-ascii 50))
    (location (string-ascii 100)))
  (let
    (
      (farmer-data (unwrap! (map-get? farmers tx-sender) err-farmer-not-found))
    )
    (asserts! (> land-size-hectares u0) err-invalid-land-size)
    
    (ok (map-set farmers tx-sender 
      (merge farmer-data {
        land-size-hectares: land-size-hectares,
        crop-type: crop-type,
        location: location
      })
    ))
  )
)

;; Subsidy allocation and claiming

(define-public (allocate-subsidy
    (round-id uint)
    (farmer-id uint)
    (amount uint))
  (let
    (
      (round-data (unwrap! (map-get? distribution-rounds round-id) err-invalid-round))
      (farmer-principal (unwrap! (map-get? farmer-id-to-principal farmer-id) err-farmer-not-found))
      (farmer-data (unwrap! (map-get? farmers farmer-principal) err-farmer-not-found))
      (current-distributed (get distributed-amount round-data))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (get active round-data) err-round-not-active)
    (asserts! (get verified farmer-data) err-farmer-not-verified)
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (<= (+ current-distributed amount) (get total-budget round-data)) err-insufficient-balance)
    
    (map-set subsidy-allocations
      { round-id: round-id, farmer-id: farmer-id }
      {
        allocated-amount: amount,
        claimed: false,
        claim-block: u0,
        allocation-block: stacks-block-height
      }
    )
    
    (map-set distribution-rounds round-id
      (merge round-data {
        distributed-amount: (+ current-distributed amount),
        farmers-benefited: (+ (get farmers-benefited round-data) u1)
      })
    )
    
    (ok amount)
  )
)

(define-public (claim-subsidy (round-id uint))
  (let
    (
      (farmer-data (unwrap! (map-get? farmers tx-sender) err-farmer-not-found))
      (farmer-id (get farmer-id farmer-data))
      (allocation (unwrap! (map-get? subsidy-allocations { round-id: round-id, farmer-id: farmer-id }) err-subsidy-not-found))
      (round-data (unwrap! (map-get? distribution-rounds round-id) err-invalid-round))
      (subsidy-amount (get allocated-amount allocation))
    )
    (asserts! (get verified farmer-data) err-farmer-not-verified)
    (asserts! (get active round-data) err-round-not-active)
    (asserts! (not (get claimed allocation)) err-already-claimed)
    (asserts! (>= (var-get contract-balance) subsidy-amount) err-insufficient-balance)
    
    ;; Mark subsidy as claimed
    (map-set subsidy-allocations
      { round-id: round-id, farmer-id: farmer-id }
      (merge allocation {
        claimed: true,
        claim-block: stacks-block-height
      })
    )
    
    ;; Update farmer's total subsidies received
    (map-set farmers tx-sender
      (merge farmer-data {
        total-subsidies-received: (+ (get total-subsidies-received farmer-data) subsidy-amount)
      })
    )
    
    ;; Record in history
    (map-set farmer-subsidy-history
      { farmer-id: farmer-id, round-id: round-id }
      {
        amount: subsidy-amount,
        claimed-at-block: stacks-block-height,
        subsidy-type: (get round-name round-data)
      }
    )
    
    ;; Update global statistics
    (var-set contract-balance (- (var-get contract-balance) subsidy-amount))
    (var-set total-subsidies-distributed (+ (var-get total-subsidies-distributed) subsidy-amount))
    
    (ok subsidy-amount)
  )
)

(define-public (batch-allocate-subsidies
    (round-id uint)
    (farmer-ids (list 10 uint))
    (amounts (list 10 uint)))
  (let
    (
      (round-data (unwrap! (map-get? distribution-rounds round-id) err-invalid-round))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (get active round-data) err-round-not-active)
    (asserts! (is-eq (len farmer-ids) (len amounts)) err-invalid-amount)
    
    (ok (fold batch-allocate-helper
      (zip farmer-ids amounts)
      { round-id: round-id, success-count: u0 }
    ))
  )
)

;; Helper function for batch allocation
(define-private (batch-allocate-helper
    (allocation-pair { farmer-id: uint, amount: uint })
    (context { round-id: uint, success-count: uint }))
  (let
    (
      (farmer-id (get farmer-id allocation-pair))
      (amount (get amount allocation-pair))
      (round-id (get round-id context))
    )
    (match (allocate-subsidy round-id farmer-id amount)
      success (merge context { success-count: (+ (get success-count context) u1) })
      error context
    )
  )
)

;; Utility function to zip two lists together
(define-private (zip (list-a (list 10 uint)) (list-b (list 10 uint)))
  (map create-pair-helper list-a list-b)
)

(define-private (create-pair-helper (a uint) (b uint))
  { farmer-id: a, amount: b }
)

;; title: fertilizer-subsidy-distribution
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

