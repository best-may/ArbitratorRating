# ArbitratorRating

A comprehensive smart contract system for dispute arbitrator reputation management on the Stacks blockchain. This contract enables users to rate arbitrators based on fairness and expertise, providing a transparent reputation system for dispute resolution platforms.

## Description

ArbitratorRating is an address reputation system smart contract that manages ratings and reputation scores for dispute arbitrators. The system allows users to submit ratings for arbitrators based on closed dispute cases, calculating aggregate fairness and expertise scores to help users identify reliable arbitrators.

## Features

- **Arbitrator Registration**: Arbitrators can register themselves in the system
- **Dispute Case Management**: Create and manage dispute cases with assigned arbitrators
- **Dual Rating System**: Rate arbitrators on both fairness and expertise (1-5 scale)
- **Reputation Scoring**: Automatic calculation of average scores with reliability indicators
- **Duplicate Prevention**: Prevents users from rating the same dispute multiple times
- **Rating Updates**: Users can update their existing ratings for arbitrators
- **Administrative Controls**: Contract owner can activate/deactivate arbitrators and pause the contract
- **Transparency**: All ratings and scores are publicly readable

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity v2
- **Epoch**: 2.5
- **Rating Scale**: 1-5 (1 = very poor, 5 = excellent)
- **Minimum Ratings for Reliable Score**: 3 ratings
- **Contract Version**: 1.0.0

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Node.js (for testing)
- Stacks CLI (for deployment)

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd ArbitratorRating
```

2. Navigate to the contract directory:
```bash
cd ArbitratorRating_contract
```

3. Install dependencies:
```bash
npm install
```

4. Run tests:
```bash
npm test
```

## Usage Examples

### Arbitrator Registration

```clarity
;; Register as an arbitrator
(contract-call? .ArbitratorRating register-arbitrator)
```

### Dispute Management

```clarity
;; Create a new dispute case
(contract-call? .ArbitratorRating create-dispute u1001 'SP1ABCD...)

;; Close a dispute case (only arbitrator or contract owner)
(contract-call? .ArbitratorRating close-dispute u1001)
```

### Rating Submission

```clarity
;; Submit rating for a closed dispute (fairness: 4, expertise: 5)
(contract-call? .ArbitratorRating submit-rating u1001 u4 u5)

;; Update an existing rating
(contract-call? .ArbitratorRating update-rating 'SP1ABCD... u5 u4)
```

### Reading Data

```clarity
;; Get arbitrator scores and statistics
(contract-call? .ArbitratorRating get-arbitrator-scores 'SP1ABCD...)

;; Check if arbitrator is registered
(contract-call? .ArbitratorRating is-arbitrator-registered 'SP1ABCD...)

;; Get dispute information
(contract-call? .ArbitratorRating get-dispute-info u1001)
```

## Contract Functions

### Public Functions

#### `register-arbitrator()`
Registers the caller as an arbitrator in the system.
- **Returns**: `(response bool uint)`
- **Errors**: `ERR-UNAUTHORIZED` if contract is inactive

#### `create-dispute(dispute-id uint, arbitrator principal)`
Creates a new dispute case with the specified arbitrator.
- **Parameters**:
  - `dispute-id`: Unique identifier for the dispute
  - `arbitrator`: Principal address of the assigned arbitrator
- **Returns**: `(response bool uint)`
- **Errors**: `ERR-NOT-FOUND`, `ERR-INVALID-PARAMS`, `ERR-UNAUTHORIZED`

#### `close-dispute(dispute-id uint)`
Closes a dispute case (only callable by arbitrator or contract owner).
- **Parameters**:
  - `dispute-id`: ID of the dispute to close
- **Returns**: `(response bool uint)`
- **Errors**: `ERR-NOT-FOUND`, `ERR-UNAUTHORIZED`

#### `submit-rating(dispute-id uint, fairness-rating uint, expertise-rating uint)`
Submits a rating for an arbitrator based on a closed dispute.
- **Parameters**:
  - `dispute-id`: ID of the closed dispute
  - `fairness-rating`: Rating for fairness (1-5)
  - `expertise-rating`: Rating for expertise (1-5)
- **Returns**: `(response bool uint)`
- **Errors**: `ERR-NOT-FOUND`, `ERR-INVALID-RATING`, `ERR-ALREADY-RATED`, `ERR-INVALID-PARAMS`

#### `update-rating(arbitrator principal, new-fairness-rating uint, new-expertise-rating uint)`
Updates an existing rating for an arbitrator.
- **Parameters**:
  - `arbitrator`: Principal address of the arbitrator
  - `new-fairness-rating`: New fairness rating (1-5)
  - `new-expertise-rating`: New expertise rating (1-5)
- **Returns**: `(response bool uint)`
- **Errors**: `ERR-NOT-FOUND`, `ERR-INVALID-RATING`, `ERR-UNAUTHORIZED`

#### Administrative Functions

- `deactivate-arbitrator(arbitrator principal)`: Deactivate an arbitrator (owner only)
- `activate-arbitrator(arbitrator principal)`: Activate an arbitrator (owner only)
- `set-contract-active(active bool)`: Pause/unpause contract (owner only)

### Read-Only Functions

#### `get-arbitrator-scores(arbitrator principal)`
Returns comprehensive scoring information for an arbitrator.
- **Returns**: Object containing average scores, total ratings, active status, and reliability indicator

#### `get-rating(arbitrator principal, rater principal)`
Gets a specific rating between a rater and arbitrator.

#### `is-arbitrator-registered(arbitrator principal)`
Checks if an arbitrator is registered in the system.

#### `get-dispute-info(dispute-id uint)`
Returns information about a specific dispute case.

#### `has-rated-dispute(dispute-id uint, rater principal)`
Checks if a user has already rated a specific dispute.

#### `get-contract-info()`
Returns contract configuration and status information.

## Data Structure

### Maps

- **arbitrator-ratings**: Individual ratings with dispute context
- **arbitrator-scores**: Aggregated scores and statistics
- **dispute-cases**: Dispute case information and status
- **dispute-ratings-tracker**: Prevents duplicate ratings per dispute
- **arbitrator-registry**: Arbitrator registration data

## Deployment Guide

### Local Development (Clarinet)

1. Start Clarinet console:
```bash
clarinet console
```

2. Deploy contract:
```clarity
::deploy_contracts
```

### Testnet Deployment

1. Configure testnet settings in `settings/Testnet.toml`
2. Deploy using Clarinet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

### Mainnet Deployment

1. Configure mainnet settings in `settings/Mainnet.toml`
2. Deploy using Clarinet:
```bash
clarinet deployments generate --mainnet
clarinet deployments apply --mainnet
```

## Security Notes

### Security Considerations

- **Access Control**: Contract owner has administrative privileges to activate/deactivate arbitrators and pause the contract
- **Rating Integrity**: Users can only rate each dispute once to prevent manipulation
- **Input Validation**: All ratings must be within the 1-5 scale range
- **Case Status**: Ratings can only be submitted for closed dispute cases
- **Update Mechanism**: Users can update their ratings, but the system maintains score integrity

### Best Practices

- Only rate arbitrators based on completed dispute cases where you were a participant
- Consider both fairness and expertise when submitting ratings
- Update ratings if your assessment changes over time
- Verify arbitrator registration before engaging their services
- Check reliability indicators (minimum 3 ratings) when evaluating arbitrators

### Error Codes

- `ERR-OWNER-ONLY (u100)`: Function restricted to contract owner
- `ERR-NOT-FOUND (u101)`: Requested data not found
- `ERR-INVALID-RATING (u102)`: Rating outside valid range (1-5)
- `ERR-ALREADY-RATED (u103)`: User has already rated this dispute
- `ERR-UNAUTHORIZED (u104)`: Unauthorized action or contract inactive
- `ERR-INVALID-PARAMS (u105)`: Invalid parameters provided

## Testing

Run the test suite:
```bash
npm test
```

Run tests with coverage:
```bash
npm run test:report
```

Watch mode for development:
```bash
npm run test:watch
```

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests for new functionality
5. Ensure all tests pass
6. Submit a pull request

## License

ISC License - see package.json for details.