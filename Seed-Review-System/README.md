# Decentralized Agricultural Seed Marketplace Smart Contract

## Overview

A peer-to-peer trading platform built on the Stacks blockchain that enables farmers to purchase quality seeds directly from verified suppliers. The platform eliminates intermediaries while providing escrow protection, seller reputation tracking, quality assurance metrics, and a transparent dispute resolution system.

## Key Features

- **Direct Peer-to-Peer Trading**: Farmers can purchase seeds directly from verified suppliers without intermediaries
- **Escrow Protection**: All transactions are held in escrow until delivery is confirmed
- **Seller Verification**: Sellers must stake collateral to participate, ensuring accountability
- **Reputation System**: Track seller performance through ratings, reviews, and sales history
- **Quality Metrics**: Listings include germination rates, maturity days, and organic certification
- **Dispute Resolution**: Built-in dispute filing and moderation system
- **Transparent Pricing**: No hidden fees, with platform fees clearly calculated

## Contract Architecture

### Data Structures

**Seed Listings**
- Seller information
- Crop type and variety details
- Pricing and availability
- Quality metrics (germination rate, maturity days)
- Organic certification status
- Expiration management

**Purchase Orders**
- Buyer and seller details
- Quantity and pricing
- Shipping information
- Order status tracking
- Timestamp records

**Seller Profiles**
- Total sales count
- Review statistics
- Average rating
- Staked collateral amount
- Reputation score
- Registration date

**Reviews**
- Rating (1-5 scale)
- Written comments
- Submission timestamp

**Disputes**
- Associated order
- Parties involved
- Reason and evidence
- Resolution details
- Moderator assignment

## Order Status Flow

1. **Pending**: Initial listing state
2. **Confirmed**: Order placed and payment escrowed
3. **Shipped**: Seller marks order as shipped
4. **Delivered**: Buyer confirms delivery, payment released
5. **Completed**: Transaction finalized
6. **Disputed**: Dispute filed, awaiting resolution
7. **Cancelled**: Listing cancelled by seller

## Core Functions

### Seller Registration

```clarity
(register-seller (stake-amount uint))
```

Registers a new seller by depositing collateral. The stake amount must meet or exceed the minimum requirement.

### Creating Listings

```clarity
(create-listing 
    (crop-type (string-ascii 50))
    (variety-name (string-ascii 50))
    (description (string-ascii 500))
    (price-per-unit uint)
    (available-quantity uint)
    (germination-rate uint)
    (maturity-days uint)
    (is-organic bool)
    (duration-in-blocks uint))
```

Creates a new seed listing with detailed specifications and quality metrics.

### Purchase Flow

```clarity
(create-order (listing-id uint) (quantity uint) (shipping-address (string-ascii 200)))
```

Initiates a purchase order. Payment is immediately transferred to escrow.

```clarity
(mark-shipped (order-id uint))
```

Seller marks the order as shipped after dispatching the seeds.

```clarity
(confirm-delivery (order-id uint))
```

Buyer confirms successful delivery, triggering payment release to the seller.

### Review System

```clarity
(submit-review (order-id uint) (rating uint) (comment (string-ascii 500)))
```

Submit a review after order delivery. Ratings range from 1 to 5 and automatically update seller reputation scores.

### Dispute Management

```clarity
(file-dispute (order-id uint) (reason (string-ascii 500)) (evidence (string-ascii 1000)))
```

File a dispute with supporting evidence. Available to both buyers and sellers.

```clarity
(resolve-dispute (dispute-id uint) (resolution-details (string-ascii 500)) (refund-buyer bool))
```

Contract owner resolves disputes by deciding fund distribution and providing resolution details.

### Stake Management

```clarity
(withdraw-stake (amount uint))
```

Sellers can withdraw stake while maintaining the minimum required amount.

## Read-Only Functions

- `get-listing`: Retrieve listing details
- `get-order`: Retrieve order information
- `get-seller-profile`: View seller profile and statistics
- `get-review`: Access order reviews
- `get-dispute`: View dispute details
- `get-escrow-balance`: Check escrowed funds
- `get-seller-stake`: View seller stake balance
- `get-platform-fee`: Current platform fee percentage
- `calculate-fee`: Calculate fee for a given amount

## Configuration Parameters

**Platform Fee**: Default 2.5% (250 basis points)
- Adjustable by contract owner
- Range: 0-10%

**Minimum Seller Stake**: Default 1,000,000 microSTX (1 STX)
- Ensures seller commitment
- Adjustable by contract owner

## Error Codes

- `ERR-UNAUTHORIZED-ACCESS (u100)`: Unauthorized operation attempt
- `ERR-RESOURCE-NOT-FOUND (u101)`: Requested resource does not exist
- `ERR-INSUFFICIENT-BALANCE (u102)`: Insufficient funds or inventory
- `ERR-PERMISSION-DENIED (u103)`: Operation not permitted for user
- `ERR-INVALID-AMOUNT (u104)`: Invalid amount specified
- `ERR-DUPLICATE-ENTRY (u105)`: Resource already exists
- `ERR-INVALID-STATE (u106)`: Operation not valid in current state
- `ERR-LISTING-EXPIRED (u107)`: Listing has expired
- `ERR-INVALID-RATING-VALUE (u108)`: Rating outside valid range
- `ERR-REVIEW-ALREADY-SUBMITTED (u109)`: Review already exists
- `ERR-DISPUTE-ALREADY-FILED (u110)`: Dispute already exists for order
- `ERR-INVALID-RESOLUTION (u111)`: Invalid dispute resolution attempt
- `ERR-VALIDATION-FAILED (u112)`: Input validation failed

## Validation Rules

**String Fields**: Must be non-empty
**Price**: 1 to 1,000,000,000,000 microSTX
**Quantity**: 1 to 1,000,000,000 units
**Germination Rate**: 0-100%
**Maturity Days**: 1-1,000 days
**Duration**: 1-1,000,000 blocks
**Rating**: 1-5 stars

## Security Features

- **Escrow Protection**: Funds locked until delivery confirmation
- **Seller Staking**: Required collateral reduces fraud risk
- **Reputation Tracking**: Transparent seller history
- **Dispute Resolution**: Fair arbitration mechanism
- **Access Controls**: Function-level permission checks
- **State Validation**: Strict order status enforcement

## Usage Example

### For Sellers

1. Register as a seller with minimum stake
2. Create seed listings with detailed specifications
3. Mark orders as shipped upon dispatch
4. Receive payment after buyer confirms delivery
5. Build reputation through positive reviews

### For Buyers

1. Browse available seed listings
2. Create purchase orders with shipping details
3. Wait for shipment notification
4. Confirm delivery to release payment
5. Submit reviews to help community

## Administrative Functions

Contract owner can:
- Resolve disputes between parties
- Update platform fee percentage
- Adjust minimum stake requirements