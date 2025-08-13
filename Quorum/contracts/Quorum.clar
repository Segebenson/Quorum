;; Quorum - Consensus and Validation Smart Contract
;; A subsidiary contract for RiskScore that handles voting, consensus, and validation mechanisms
;; Ensures democratic decision-making and multi-validator consensus for risk assessments

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_NOT_FOUND (err u101))
(define-constant ERR_INVALID_INPUT (err u102))
(define-constant ERR_PROPOSAL_EXISTS (err u103))
(define-constant ERR_PROPOSAL_EXPIRED (err u104))
(define-constant ERR_ALREADY_VOTED (err u105))
(define-constant ERR_INSUFFICIENT_VALIDATORS (err u106))
(define-constant ERR_CONSENSUS_NOT_REACHED (err u107))
(define-constant ERR_INVALID_VALIDATOR (err u108))
(define-constant ERR_PROPOSAL_NOT_ACTIVE (err u109))

;; Consensus thresholds and parameters
(define-constant MIN_VALIDATORS u3)
(define-constant CONSENSUS_THRESHOLD u67) ;; 67% majority required
(define-constant PROPOSAL_DURATION u1008) ;; ~1 week in blocks
(define-constant MAX_VALIDATORS u21) ;; Odd number for tie-breaking
(define-constant VALIDATOR_STAKE_REQUIRED u1000000) ;; 1 STX minimum stake

;; Data Variables
(define-data-var total-proposals uint u0)
(define-data-var active-validators uint u0)
(define-data-var quorum-active bool true)
(define-data-var min-participation uint u51) ;; 51% minimum participation

;; Validator management
(define-map validators
  { validator: principal }
  {
    stake: uint,
    reputation: uint,
    votes-cast: uint,
    votes-correct: uint,
    join-date: uint,
    is-active: bool,
    last-activity: uint
  }
)

;; Proposal management
(define-map proposals
  { proposal-id: uint }
  {
    proposer: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    proposal-type: (string-ascii 20),
    target-contract: (optional principal),
    target-data: (optional (string-ascii 200)),
    votes-for: uint,
    votes-against: uint,
    votes-abstain: uint,
    total-votes: uint,
    start-block: uint,
    end-block: uint,
    status: (string-ascii 20),
    execution-block: (optional uint),
    result: (optional bool)
  }
)

;; Voting records
(define-map votes
  { proposal-id: uint, validator: principal }
  {
    vote: (string-ascii 10),
    voting-power: uint,
    timestamp: uint,
    rationale: (optional (string-ascii 200))
  }
)

;; Consensus results for external contracts
(define-map consensus-results
  { result-id: uint }
  {
    proposal-id: uint,
    consensus-reached: bool,
    final-decision: bool,
    participation-rate: uint,
    consensus-percentage: uint,
    execution-timestamp: uint,
    validators-count: uint
  }
)

;; Validator performance tracking
(define-map validator-performance
  { validator: principal, period: uint }
  {
    proposals-participated: uint,
    correct-predictions: uint,
    reputation-change: int,
    stake-rewards: uint
  }
)

;; Read-only functions

;; Get validator information
(define-read-only (get-validator (validator principal))
  (map-get? validators { validator: validator })
)

;; Get proposal details
(define-read-only (get-proposal (proposal-id uint))
  (map-get? proposals { proposal-id: proposal-id })
)

;; Get voting record
(define-read-only (get-vote (proposal-id uint) (validator principal))
  (map-get? votes { proposal-id: proposal-id, validator: validator })
)

;; Get consensus result
(define-read-only (get-consensus-result (result-id uint))
  (map-get? consensus-results { result-id: result-id })
)

;; Check if validator is active and eligible
(define-read-only (is-validator-eligible (validator principal))
  (match (map-get? validators { validator: validator })
    validator-data 
    (and 
      (get is-active validator-data)
      (>= (get stake validator-data) VALIDATOR_STAKE_REQUIRED)
      (>= (get reputation validator-data) u50)
    )
    false
  )
)

;; Check if proposal is active
(define-read-only (is-proposal-active (proposal-id uint))
  (match (map-get? proposals { proposal-id: proposal-id })
    proposal 
    (and 
      (is-eq (get status proposal) "active")
      (<= stacks-block-height (get end-block proposal))
      (>= stacks-block-height (get start-block proposal))
    )
    false
  )
)

;; Calculate voting power based on stake and reputation
(define-read-only (calculate-voting-power (validator principal))
  (match (map-get? validators { validator: validator })
    validator-data
    (let (
      (base-power (/ (get stake validator-data) u100000))
      (reputation-bonus (/ (get reputation validator-data) u10))
    )
      (+ base-power reputation-bonus)
    )
    u0
  )
)

;; Check consensus status for a proposal
(define-read-only (check-consensus (proposal-id uint))
  (match (map-get? proposals { proposal-id: proposal-id })
    proposal
    (let (
      (total-votes (get total-votes proposal))
      (votes-for (get votes-for proposal))
      (votes-against (get votes-against proposal))
      (participation-rate (if (> (var-get active-validators) u0)
                           (/ (* total-votes u100) (var-get active-validators))
                           u0))
      (consensus-rate (if (> total-votes u0)
                       (/ (* votes-for u100) total-votes)
                       u0))
    )
      {
        proposal-id: proposal-id,
        participation-rate: participation-rate,
        consensus-rate: consensus-rate,
        consensus-reached: (and 
          (>= participation-rate (var-get min-participation))
          (>= consensus-rate CONSENSUS_THRESHOLD)
        ),
        votes-for: votes-for,
        votes-against: votes-against,
        total-votes: total-votes
      }
    )
    {
      proposal-id: proposal-id,
      participation-rate: u0,
      consensus-rate: u0,
      consensus-reached: false,
      votes-for: u0,
      votes-against: u0,
      total-votes: u0
    }
  )
)

;; Get active validators count
(define-read-only (get-active-validators-count)
  (var-get active-validators)
)

;; Get quorum statistics
(define-read-only (get-quorum-stats)
  {
    total-proposals: (var-get total-proposals),
    active-validators: (var-get active-validators),
    min-participation: (var-get min-participation),
    consensus-threshold: CONSENSUS_THRESHOLD,
    quorum-active: (var-get quorum-active)
  }
)

;; Private functions

;; Update validator reputation based on vote outcome
(define-private (update-validator-reputation (validator principal) (was-correct bool))
  (match (map-get? validators { validator: validator })
    validator-data
    (let (
      (current-reputation (get reputation validator-data))
      (reputation-change (if was-correct u5 u2)) ;; Changed to uint values
      (new-reputation (if was-correct
                       (+ current-reputation reputation-change)
                       (if (>= current-reputation reputation-change)
                         (- current-reputation reputation-change)
                         u0))) ;; Handle underflow protection
      (max-reputation (if (> new-reputation u100) u100 new-reputation))
    )
      (map-set validators
        { validator: validator }
        (merge validator-data { reputation: max-reputation })
      )
    )
    false
  )
)

;; Validate proposal input
(define-private (validate-proposal-input 
  (title (string-ascii 100))
  (description (string-ascii 500))
  (proposal-type (string-ascii 20))
)
  (and 
    (> (len title) u0)
    (> (len description) u10)
    (> (len proposal-type) u0)
    (<= (len title) u100)
    (<= (len description) u500)
    (<= (len proposal-type) u20)
  )
)

;; Check if validator has already voted
(define-private (has-voted (proposal-id uint) (validator principal))
  (is-some (map-get? votes { proposal-id: proposal-id, validator: validator }))
)

;; Calculate final consensus and update proposal
(define-private (finalize-proposal (proposal-id uint))
  (match (map-get? proposals { proposal-id: proposal-id })
    proposal
    (let (
      (consensus-check (check-consensus proposal-id))
      (consensus-reached (get consensus-reached consensus-check))
      (final-decision (> (get votes-for proposal) (get votes-against proposal)))
    )
      (map-set proposals
        { proposal-id: proposal-id }
        (merge proposal {
          status: (if consensus-reached "executed" "failed"),
          execution-block: (some stacks-block-height),
          result: (some (and consensus-reached final-decision))
        })
      )
      
      ;; Store consensus result
      (map-set consensus-results
        { result-id: proposal-id }
        {
          proposal-id: proposal-id,
          consensus-reached: consensus-reached,
          final-decision: (and consensus-reached final-decision),
          participation-rate: (get participation-rate consensus-check),
          consensus-percentage: (get consensus-rate consensus-check),
          execution-timestamp: stacks-block-height,
          validators-count: (var-get active-validators)
        }
      )
      
      (ok consensus-reached)
    )
    ERR_NOT_FOUND
  )
)

;; Public functions

;; Register as a validator
(define-public (register-validator (stake-amount uint))
  (let (
    (current-validators (var-get active-validators))
  )
    (asserts! (var-get quorum-active) ERR_UNAUTHORIZED)
    (asserts! (>= stake-amount VALIDATOR_STAKE_REQUIRED) ERR_INVALID_INPUT)
    (asserts! (< current-validators MAX_VALIDATORS) ERR_INVALID_INPUT)
    (asserts! (is-none (map-get? validators { validator: tx-sender })) ERR_PROPOSAL_EXISTS)
    
    ;; Transfer stake to contract
    (try! (stx-transfer? stake-amount tx-sender (as-contract tx-sender)))
    
    ;; Register validator
    (map-set validators
      { validator: tx-sender }
      {
        stake: stake-amount,
        reputation: u75, ;; Starting reputation
        votes-cast: u0,
        votes-correct: u0,
        join-date: stacks-block-height,
        is-active: true,
        last-activity: stacks-block-height
      }
    )
    
    ;; Update active validators count
    (var-set active-validators (+ current-validators u1))
    
    (ok true)
  )
)

;; Create a new proposal
(define-public (create-proposal 
  (title (string-ascii 100))
  (description (string-ascii 500))
  (proposal-type (string-ascii 20))
  (target-contract (optional principal))
  (target-data (optional (string-ascii 200)))
)
  (let (
    (proposal-id (+ (var-get total-proposals) u1))
    (end-block (+ stacks-block-height PROPOSAL_DURATION))
  )
    (asserts! (var-get quorum-active) ERR_UNAUTHORIZED)
    (asserts! (is-validator-eligible tx-sender) ERR_INVALID_VALIDATOR)
    (asserts! (validate-proposal-input title description proposal-type) ERR_INVALID_INPUT)
    (asserts! (>= (var-get active-validators) MIN_VALIDATORS) ERR_INSUFFICIENT_VALIDATORS)
    
    ;; Create proposal
    (map-set proposals
      { proposal-id: proposal-id }
      {
        proposer: tx-sender,
        title: title,
        description: description,
        proposal-type: proposal-type,
        target-contract: target-contract,
        target-data: target-data,
        votes-for: u0,
        votes-against: u0,
        votes-abstain: u0,
        total-votes: u0,
        start-block: stacks-block-height,
        end-block: end-block,
        status: "active",
        execution-block: none,
        result: none
      }
    )
    
    ;; Update total proposals count
    (var-set total-proposals proposal-id)
    
    (ok proposal-id)
  )
)

;; Cast a vote on a proposal
(define-public (cast-vote 
  (proposal-id uint)
  (vote (string-ascii 10))
  (rationale (optional (string-ascii 200)))
)
  (let (
    (voting-power (calculate-voting-power tx-sender))
    (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) ERR_NOT_FOUND))
  )
    (asserts! (var-get quorum-active) ERR_UNAUTHORIZED)
    (asserts! (is-validator-eligible tx-sender) ERR_INVALID_VALIDATOR)
    (asserts! (is-proposal-active proposal-id) ERR_PROPOSAL_NOT_ACTIVE)
    (asserts! (not (has-voted proposal-id tx-sender)) ERR_ALREADY_VOTED)
    (asserts! (or (is-eq vote "for") (is-eq vote "against") (is-eq vote "abstain")) ERR_INVALID_INPUT)
    
    ;; Record the vote
    (map-set votes
      { proposal-id: proposal-id, validator: tx-sender }
      {
        vote: vote,
        voting-power: voting-power,
        timestamp: stacks-block-height,
        rationale: rationale
      }
    )
    
    ;; Update proposal vote counts
    (map-set proposals
      { proposal-id: proposal-id }
      (merge proposal {
        votes-for: (if (is-eq vote "for") 
                     (+ (get votes-for proposal) voting-power)
                     (get votes-for proposal)),
        votes-against: (if (is-eq vote "against")
                        (+ (get votes-against proposal) voting-power)
                        (get votes-against proposal)),
        votes-abstain: (if (is-eq vote "abstain")
                        (+ (get votes-abstain proposal) voting-power)
                        (get votes-abstain proposal)),
        total-votes: (+ (get total-votes proposal) voting-power)
      })
    )
    
    ;; Update validator stats
    (match (map-get? validators { validator: tx-sender })
      validator-data
      (map-set validators
        { validator: tx-sender }
        (merge validator-data {
          votes-cast: (+ (get votes-cast validator-data) u1),
          last-activity: stacks-block-height
        })
      )
      false
    )
    
    (ok true)
  )
)

;; Execute a proposal (finalize consensus)
(define-public (execute-proposal (proposal-id uint))
  (let (
    (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) ERR_NOT_FOUND))
  )
    (asserts! (var-get quorum-active) ERR_UNAUTHORIZED)
    (asserts! (is-validator-eligible tx-sender) ERR_INVALID_VALIDATOR)
    (asserts! (>= stacks-block-height (get end-block proposal)) ERR_PROPOSAL_NOT_ACTIVE)
    (asserts! (is-eq (get status proposal) "active") ERR_PROPOSAL_NOT_ACTIVE)
    
    ;; Finalize the proposal
    (finalize-proposal proposal-id)
  )
)

;; Increase validator stake
(define-public (increase-stake (additional-amount uint))
  (match (map-get? validators { validator: tx-sender })
    validator-data
    (begin
      (asserts! (var-get quorum-active) ERR_UNAUTHORIZED)
      (asserts! (> additional-amount u0) ERR_INVALID_INPUT)
      
      ;; Transfer additional stake
      (try! (stx-transfer? additional-amount tx-sender (as-contract tx-sender)))
      
      ;; Update validator stake
      (map-set validators
        { validator: tx-sender }
        (merge validator-data {
          stake: (+ (get stake validator-data) additional-amount),
          last-activity: stacks-block-height
        })
      )
      
      (ok true)
    )
    ERR_INVALID_VALIDATOR
  )
)

;; Withdraw from validator stake (partial)
(define-public (withdraw-stake (amount uint))
  (match (map-get? validators { validator: tx-sender })
    validator-data
    (let (
      (current-stake (get stake validator-data))
      (remaining-stake (- current-stake amount))
    )
      (asserts! (var-get quorum-active) ERR_UNAUTHORIZED)
      (asserts! (> amount u0) ERR_INVALID_INPUT)
      (asserts! (>= remaining-stake VALIDATOR_STAKE_REQUIRED) ERR_INVALID_INPUT)
      
      ;; Update validator stake
      (map-set validators
        { validator: tx-sender }
        (merge validator-data {
          stake: remaining-stake,
          last-activity: stacks-block-height
        })
      )
      
      ;; Transfer stake back to validator
      (as-contract (stx-transfer? amount tx-sender tx-sender))
    )
    ERR_INVALID_VALIDATOR
  )
)

;; Deactivate validator (emergency exit)
(define-public (deactivate-validator)
  (match (map-get? validators { validator: tx-sender })
    validator-data
    (begin
      (asserts! (var-get quorum-active) ERR_UNAUTHORIZED)
      (asserts! (get is-active validator-data) ERR_INVALID_VALIDATOR)
      
      ;; Deactivate validator
      (map-set validators
        { validator: tx-sender }
        (merge validator-data {
          is-active: false,
          last-activity: stacks-block-height
        })
      )
      
      ;; Decrease active validators count
      (var-set active-validators (- (var-get active-validators) u1))
      
      ;; Return stake after deactivation period (simplified here)
      (as-contract (stx-transfer? (get stake validator-data) tx-sender tx-sender))
    )
    ERR_INVALID_VALIDATOR
  )
)

;; Admin functions

;; Add validator (admin only, for emergency situations)
(define-public (admin-add-validator (validator principal) (initial-stake uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (var-get quorum-active) ERR_UNAUTHORIZED)
    (asserts! (< (var-get active-validators) MAX_VALIDATORS) ERR_INVALID_INPUT)
    (asserts! (is-none (map-get? validators { validator: validator })) ERR_PROPOSAL_EXISTS)
    
    (map-set validators
      { validator: validator }
      {
        stake: initial-stake,
        reputation: u75,
        votes-cast: u0,
        votes-correct: u0,
        join-date: stacks-block-height,
        is-active: true,
        last-activity: stacks-block-height
      }
    )
    
    (var-set active-validators (+ (var-get active-validators) u1))
    
    (ok true)
  )
)

;; Update minimum participation requirement
(define-public (update-min-participation (new-min uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (and (> new-min u0) (<= new-min u100)) ERR_INVALID_INPUT)
    
    (var-set min-participation new-min)
    (ok true)
  )
)

;; Toggle quorum status
(define-public (toggle-quorum-status)
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    
    (var-set quorum-active (not (var-get quorum-active)))
    (ok (var-get quorum-active))
  )
)

;; Emergency pause all operations
(define-public (emergency-pause)
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    
    (var-set quorum-active false)
    (ok true)
  )
)