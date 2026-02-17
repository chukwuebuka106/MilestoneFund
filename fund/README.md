# MilestoneFund 

A decentralized milestone-based crowdfunding platform built on the Stacks blockchain. MilestoneFund enables transparent, trustless crowdfunding where funds are released incrementally based on milestone completion, voted on by backers.

## Overview

MilestoneFund solves the trust problem in traditional crowdfunding by:
- Locking funds in a smart contract until milestones are completed
- Giving backers voting power to approve milestone completion
- Enabling automatic refunds if campaigns fail to reach their goals
- Providing transparency through on-chain verification

## Features

### For Campaign Creators
- **Create Campaigns**: Set funding goals, deadlines, and detailed descriptions
- **Define Milestones**: Break down your project into measurable milestones with specific funding amounts
- **Request Payouts**: Initiate voting when milestones are completed
- **Withdraw Funds**: Access funds after milestone approval by backers

### For Backers
- **Back Campaigns**: Support projects with STX tokens
- **Vote on Milestones**: Approve or reject milestone completion (votes weighted by contribution)
- **Get Refunds**: Automatically claim refunds if campaigns fail
- **Transparent Tracking**: View all campaign progress on-chain

## Smart Contract Functions

### Campaign Management

#### `create-campaign`
Create a new crowdfunding campaign.
```clarity
(create-campaign 
  (title (string-ascii 100))
  (description (string-ascii 500))
  (goal-amount uint)
  (duration-blocks uint))
```

#### `add-milestone`
Add a milestone to your campaign (creator only).
```clarity
(add-milestone
  (campaign-id uint)
  (description (string-ascii 300))
  (amount uint)
  (milestone-duration uint))
```

#### `cancel-campaign`
Cancel a campaign before any milestones are paid (creator only).
```clarity
(cancel-campaign (campaign-id uint))
```

### Backing & Contributions

#### `back-campaign`
Contribute STX to a campaign.
```clarity
(back-campaign (campaign-id uint) (amount uint))
```

#### `claim-refund`
Claim refund if campaign failed or was cancelled.
```clarity
(claim-refund (campaign-id uint))
```

### Milestone Management

#### `request-milestone-payout`
Request payout for a completed milestone (initiates voting).
```clarity
(request-milestone-payout (campaign-id uint) (milestone-id uint))
```

#### `vote-on-milestone`
Vote on whether a milestone has been completed.
```clarity
(vote-on-milestone 
  (campaign-id uint) 
  (milestone-id uint) 
  (approve bool))
```

#### `finalize-milestone-vote`
Finalize voting and determine milestone approval.
```clarity
(finalize-milestone-vote (campaign-id uint) (milestone-id uint))
```

#### `withdraw-milestone`
Withdraw approved milestone funds (creator only).
```clarity
(withdraw-milestone (campaign-id uint) (milestone-id uint))
```

### Read-Only Functions
```clarity
(get-campaign (campaign-id uint))
(get-milestone (campaign-id uint) (milestone-id uint))
(get-contribution (campaign-id uint) (backer principal))
(get-milestone-vote (campaign-id uint) (milestone-id uint) (voter principal))
(get-campaign-nonce)
```

## Campaign Lifecycle

1. **Creation**: Creator launches campaign with goal and deadline
2. **Milestone Setup**: Creator defines milestones with specific amounts
3. **Funding Period**: Backers contribute STX to the campaign
4. **Milestone Completion**: 
   - Creator completes work and requests milestone payout
   - Voting period begins
   - Backers vote on milestone completion (weighted by contribution)
   - Votes are finalized after deadline
5. **Fund Release**: If approved, creator withdraws milestone funds
6. **Repeat**: Process continues for each milestone
7. **Completion or Refund**: Campaign completes successfully or backers claim refunds

## Getting Started

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Stacks smart contract development tool
- [Stacks Wallet](https://www.hiro.so/wallet) - For interacting with the contract

### Installation

1. Clone the repository:
```bash
git clone https://github.com/chukwuebuka106/MilestoneFund.git
cd milestonefund
```

2. Install Clarinet (if not already installed):
```bash
# macOS
brew install clarinet

# Windows/Linux
# Follow instructions at https://github.com/hirosystems/clarinet
```

3. Check the contract:
```bash
clarinet check
```

### Deployment

1. Configure your deployment settings in `settings/Devnet.toml` and `settings/Testnet.toml`

2. Deploy to testnet:
```bash
clarinet deployments apply -p testnet
```

3. Deploy to mainnet:
```bash
clarinet deployments apply -p mainnet
```

## Example Usage

### Creating a Campaign
```clarity
;; Create a campaign for a mobile app
(contract-call? .milestone-fund create-campaign
  "Decentralized Social App"
  "Building a privacy-focused social network on Stacks"
  u10000000000 ;; 10,000 STX goal
  u4320) ;; ~30 days (assuming 10 min blocks)
```

### Adding Milestones
```clarity
;; Milestone 1: Design and Planning
(contract-call? .milestone-fund add-milestone
  u0 ;; campaign-id
  "Complete UI/UX design and technical architecture"
  u2000000000 ;; 2,000 STX
  u1440) ;; ~10 days voting period

;; Milestone 2: MVP Development
(contract-call? .milestone-fund add-milestone
  u0
  "Launch MVP with core features"
  u5000000000 ;; 5,000 STX
  u1440)
```

### Backing a Campaign
```clarity
;; Back campaign with 100 STX
(contract-call? .milestone-fund back-campaign
  u0 ;; campaign-id
  u100000000) ;; 100 STX (in micro-STX)
```

## Security Considerations

- Funds are locked in the contract until milestones are approved
- Voting is weighted by contribution amount to prevent Sybil attacks
- Creators cannot withdraw funds without backer approval
- Automatic refunds if campaign fails to reach goal by deadline
- Campaign cancellation only allowed before any milestone payouts

## Roadmap

- [ ] Multi-token support (not just STX)
- [ ] Partial refunds for cancelled campaigns
- [ ] Campaign update posting system
- [ ] Reputation system for creators
- [ ] Integration with Bitcoin Layer 1 for additional security
- [ ] Mobile app interface
- [ ] Analytics dashboard