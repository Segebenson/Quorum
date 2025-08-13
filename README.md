# Quorum - Consensus and Validation Smart Contract

A decentralized governance and consensus mechanism built on the Stacks blockchain using Clarity smart contracts. Quorum enables democratic decision-making through a validator-based voting system with stake-weighted consensus.

## Overview

Quorum is designed as a subsidiary contract for RiskScore that handles voting, consensus, and validation mechanisms. It ensures democratic decision-making and multi-validator consensus for risk assessments and other governance proposals.

## Key Features

### Validator System
- **Stake-based participation**: Validators must stake a minimum of 1 STX to participate
- **Reputation scoring**: Dynamic reputation system that rewards accurate votes and penalizes poor decisions
- **Weighted voting power**: Voting power calculated based on both stake amount and reputation score
- **Maximum validator limit**: Supports up to 21 validators to ensure efficient consensus

### Proposal Management
- **Flexible proposal types**: Support for various proposal categories with customizable parameters
- **Time-bounded voting**: Proposals have a defined voting period (~1 week in blocks)
- **Comprehensive tracking**: Full audit trail of all proposals and voting activities
- **Target contract integration**: Proposals can specify target contracts for execution

### Consensus Mechanism
- **67% majority threshold**: Requires 67% consensus for proposal approval
- **Minimum participation**: 51% of active validators must participate for valid consensus
- **Automatic finalization**: Proposals are automatically finalized after voting period ends
- **Result storage**: Consensus results are permanently stored for reference

## Core Functions

### Validator Operations

#### Register as Validator
```clarity
(register-validator (stake-amount uint))
```
Join the validator network by staking the required amount.

#### Increase Stake
```clarity
(increase-stake (additional-amount uint))
```
Add more STX to your validator stake to increase voting power.

#### Withdraw Stake
```clarity
(withdraw-stake (amount uint))
```
Partially withdraw stake while maintaining minimum requirement.

#### Deactivate Validator
```clarity
(deactivate-validator)
```
Exit the validator network and recover staked funds.

### Proposal Operations

#### Create Proposal
```clarity
(create-proposal (title (string-ascii 100)) 
                (description (string-ascii 500))
                (proposal-type (string-ascii 20))
                (target-contract (optional principal))
                (target-data (optional (string-ascii 200))))
```
Submit a new proposal for validator consideration.

#### Cast Vote
```clarity
(cast-vote (proposal-id uint)
          (vote (string-ascii 10))
          (rationale (optional (string-ascii 200))))
```
Vote on active proposals. Supports "for", "against", and "abstain" options.

#### Execute Proposal
```clarity
(execute-proposal (proposal-id uint))
```
Finalize a proposal after its voting period has ended.

### Read-Only Functions

#### Get Validator Information
```clarity
(get-validator (validator principal))
```
Retrieve complete validator profile including stake, reputation, and activity metrics.

#### Get Proposal Details
```clarity
(get-proposal (proposal-id uint))
```
Access comprehensive proposal information including vote counts and status.

#### Check Consensus Status
```clarity
(check-consensus (proposal-id uint))
```
Real-time consensus calculation showing participation rates and current standings.

#### Validator Eligibility Check
```clarity
(is-validator-eligible (validator principal))
```
Verify if a validator meets all requirements for participation.

#### Quorum Statistics
```clarity
(get-quorum-stats)
```
System-wide statistics including active validators and configuration parameters.

## Governance Parameters

### Consensus Requirements
- **Minimum Validators**: 3 validators required for system operation
- **Consensus Threshold**: 67% majority required for proposal approval
- **Minimum Participation**: 51% of validators must participate
- **Proposal Duration**: Approximately 1 week voting period

### Validator Requirements
- **Minimum Stake**: 1,000,000 microSTX (1 STX)
- **Starting Reputation**: 75 points for new validators
- **Minimum Reputation**: 50 points to maintain voting eligibility
- **Maximum Validators**: 21 active validators

### Reputation System
- **Correct Vote Reward**: +5 reputation points
- **Incorrect Vote Penalty**: -2 reputation points
- **Maximum Reputation**: Capped at 100 points
- **Underflow Protection**: Reputation cannot go below 0

## Voting Power Calculation

Voting power is determined by a combination of stake and reputation:

```
Base Power = Stake Amount ÷ 100,000
Reputation Bonus = Reputation ÷ 10
Total Voting Power = Base Power + Reputation Bonus
```

This system ensures that both financial commitment and historical accuracy influence decision-making power.

## Administrative Functions

The contract owner has access to emergency administrative functions:

- **Add Emergency Validator**: Bypass normal registration in critical situations
- **Update Participation Requirements**: Modify minimum participation thresholds
- **Toggle Quorum Status**: Enable/disable the entire system
- **Emergency Pause**: Immediately halt all operations

## Security Features

### Stake Protection
- Funds are held securely in the contract during validation period
- Withdrawal protection ensures minimum stake requirements are maintained
- Emergency exit mechanism allows validators to recover funds

### Vote Integrity
- Single vote per validator per proposal enforcement
- Time-bounded voting prevents late manipulation
- Comprehensive audit trail for all voting activities

### Access Control
- Role-based permissions for different function categories
- Owner-only administrative functions
- Validator eligibility verification for all voting operations

## Integration Guidelines

### For DApp Developers
The Quorum contract exposes read-only functions that can be called by external applications to:
- Check consensus results for integration with other contracts
- Monitor validator performance and reputation
- Access proposal history and voting patterns

### For Other Smart Contracts
Contracts can integrate with Quorum by:
- Checking consensus results using `get-consensus-result`
- Validating proposal outcomes before execution
- Implementing governance decisions based on Quorum votes

## Contract Architecture

The Quorum contract uses several data maps for efficient storage:
- **validators**: Core validator information and metrics
- **proposals**: Complete proposal lifecycle management
- **votes**: Individual voting records with rationale
- **consensus-results**: Finalized decision outcomes
- **validator-performance**: Historical performance tracking

This architecture enables efficient querying while maintaining complete transparency and auditability of all governance activities.

## Usage Examples

### Basic Validator Workflow
1. Stake STX tokens to become a validator
2. Participate in proposal voting during active periods
3. Build reputation through accurate voting
4. Increase stake to gain more voting power
5. Withdraw or exit when needed
