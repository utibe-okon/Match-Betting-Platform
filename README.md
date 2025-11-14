# Match Betting Platform

## Overview
A decentralized sports betting platform that enables users to place bets on match outcomes with automated settlement and proportional payouts. The contract supports three-way betting (Team A wins, Team B wins, or Draw).

## Key Features

### 🎯 Core Functionality
- **Match Creation**: Contract owner creates matches with team names, betting deadlines, and assigned oracles
- **Three-Way Betting**: Users can bet on Team A win (outcome 1), Team B win (outcome 2), or Draw (outcome 3)
- **Separate Pool Management**: Each outcome has its own betting pool
- **Oracle-Based Settlement**: Trusted oracles settle matches after completion
- **Proportional Payouts**: Winners share the total pool proportionally based on their stake

### 🔒 Security Features
- Owner-only match creation
- Oracle-only settlement authority
- One bet per user per match
- Betting deadline enforcement
- Double-claim prevention
- Settled match protection

## Contract Functions

### Public Functions

#### `create-match`
```clarity
(create-match (team-a string) (team-b string) (start-time uint) (betting-deadline uint) (oracle principal))
```
- **Access**: Contract owner only
- **Purpose**: Creates a new betting match
- **Parameters**:
  - `team-a`: Name of first team (max 50 characters)
  - `team-b`: Name of second team (max 50 characters)
  - `start-time`: Block height when match starts
  - `betting-deadline`: Block height when betting closes
  - `oracle`: Principal address authorized to settle the match
- **Returns**: Match ID

#### `place-bet`
```clarity
(place-bet (match-id uint) (outcome uint) (amount uint))
```
- **Access**: Any user
- **Purpose**: Place a bet on a match outcome
- **Parameters**:
  - `match-id`: ID of the match
  - `outcome`: 1 (Team A), 2 (Team B), or 3 (Draw)
  - `amount`: Bet amount in microSTX
- **Requirements**: 
  - Betting deadline not passed
  - User hasn't already bet on this match
  - Valid outcome selection
- **Action**: Transfers STX to contract

#### `settle-match`
```clarity
(settle-match (match-id uint) (winner uint))
```
- **Access**: Assigned oracle only
- **Purpose**: Records the match outcome
- **Parameters**:
  - `match-id`: ID of the match
  - `winner`: 1 (Team A), 2 (Team B), or 3 (Draw)
- **Requirements**: Match has started, not already settled

#### `claim-winnings`
```clarity
(claim-winnings (match-id uint))
```
- **Access**: Any user with winning bet
- **Purpose**: Claim proportional winnings from the total pool
- **Payout Formula**: 
  ```
  payout = (user_bet × total_pool) / winning_pool
  ```
- **Requirements**: Match settled, user bet on winning outcome, not already claimed

### Read-Only Functions

#### `get-match`
Returns complete match information including pools and settlement status

#### `get-bet`
Returns user's bet details for a specific match

#### `calculate-potential-winnings`
Calculates potential payout if user's bet wins (before settlement)

#### `get-match-count`
Returns total number of matches created

## Data Structures

### Match Data
```clarity
{
  team-a: string,
  team-b: string,
  start-time: uint,
  betting-deadline: uint,
  total-pool: uint,
  team-a-pool: uint,
  team-b-pool: uint,
  draw-pool: uint,
  settled: bool,
  winner: optional uint,
  oracle: principal
}
```

### Bet Data
```clarity
{
  outcome: uint,
  amount: uint,
  claimed: bool
}
```

## Usage Example

### Creating a Match
```clarity
(contract-call? .match-betting create-match 
  "Manchester United" 
  "Liverpool" 
  u1000000      ;; start block
  u999000       ;; betting deadline
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)  ;; oracle
```

### Placing a Bet
```clarity
;; Bet 10 STX on Team A to win
(contract-call? .match-betting place-bet 
  u1          ;; match-id
  u1          ;; outcome (Team A)
  u10000000)  ;; 10 STX in microSTX
```

### Settling a Match
```clarity
;; Oracle settles: Team A wins
(contract-call? .match-betting settle-match u1 u1)
```

### Claiming Winnings
```clarity
(contract-call? .match-betting claim-winnings u1)
```

## Payout Calculation

The contract uses a proportional payout system:

**Example:**
- Total Pool: 100 STX
- Team A Pool: 40 STX
- Team B Pool: 60 STX
- Team A wins

If you bet 10 STX on Team A:
```
Your Payout = (10 × 100) / 40 = 25 STX
```

This includes your original stake plus winnings (15 STX profit).

## Error Codes

| Code | Error | Description |
|------|-------|-------------|
| u100 | err-owner-only | Function restricted to contract owner |
| u101 | err-not-found | Match or bet not found |
| u102 | err-already-exists | User already bet on this match |
| u103 | err-betting-closed | Betting deadline has passed |
| u104 | err-insufficient-funds | Invalid bet amount |
| u105 | err-invalid-outcome | Invalid outcome selection |
| u106 | err-already-settled | Match already settled |
| u107 | err-not-settled | Match not yet settled |

## Best Practices

### For Contract Owners
1. Set reasonable betting deadlines before match start
2. Choose trusted oracles with good reputation
3. Ensure start-time > betting-deadline

### For Bettors
1. Check potential winnings before betting
2. Bet before the deadline
3. Only one bet per match - choose wisely
4. Claim winnings promptly after settlement

### For Oracles
1. Settle matches only after confirmed results
2. Use correct outcome values (1, 2, or 3)
3. Settle as soon as possible after match completion

## Security Considerations

- ✅ **Immutable Bets**: Once placed, bets cannot be changed
- ✅ **Fair Distribution**: Payouts calculated proportionally
- ✅ **No Withdrawal**: Contract owner cannot withdraw funds
- ✅ **Oracle Trust**: Settlement depends on oracle integrity
- ✅ **Automated Payouts**: No manual intervention needed

## Testing Checklist

- [ ] Create match with valid parameters
- [ ] Place bets on all three outcomes
- [ ] Verify betting closes at deadline
- [ ] Test settlement by oracle
- [ ] Verify payout calculations
- [ ] Test claim prevention for losers
- [ ] Test double-claim prevention
- [ ] Verify potential winnings calculator

