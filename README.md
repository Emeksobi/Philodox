# Philodox - Decentralized Book Publishing Protocol

A revolutionary smart contract for the Stacks blockchain that enables direct author-reader connections through serialized content publishing with innovative patronage mechanics.

## Overview

Philodox introduces a novel approach to book publishing that eliminates traditional intermediaries, allowing authors to publish serialized content directly to readers while maintaining full creative and financial control. The protocol features time-gated early access, tiered patronage systems, and transparent on-chain revenue distribution.

## Core Features

### For Authors

**Direct Publishing**
- Create books with customizable pricing and chapter structure
- Publish chapters incrementally to build audience engagement
- Retain 98% of all revenue (2% platform fee)
- Immutable proof of authorship and publication timestamps

**Collaborative Writing**
- Add co-authors with configurable revenue splits
- Transparent on-chain royalty distribution
- Support for multiple contributors per book

**Author Profiles**
- Create verifiable author identities
- Track lifetime earnings and publication history
- Build reputation through verified status

### For Readers

**Flexible Purchasing Options**
- Buy individual chapters at base price
- Purchase complete books with 20% discount
- Permanent access to purchased content via content hashes

**Patronage System**
Three-tier early supporter program:
- **Bronze Tier**: 10% lifetime discount on all content
- **Silver Tier**: 15% lifetime discount on all content
- **Gold Tier**: 25% lifetime discount on all content

**Early Access Benefits**
- Patrons get 24-hour early access to new chapters
- Discounts stack on top of bulk purchase discounts
- Support authors you believe in before they're popular

### Platform Benefits

**Transparency**
- All transactions recorded on-chain
- Verifiable ownership and access rights
- Clear revenue tracking for tax and accounting

**Content Ownership**
- IPFS content hashes ensure decentralized storage
- Censorship-resistant content distribution
- True digital ownership without DRM

## Smart Contract Architecture

### Data Structures

**Books**
- Metadata: title, description, cover URI, genre
- Economics: base pricing, total revenue, patron count
- Progress tracking: chapter completion status

**Chapters**
- Content hash for decentralized storage
- Individual pricing and revenue metrics
- Publication timestamps for early access control

**Purchases**
- Chapter-level ownership tracking
- Full book access rights
- Historical purchase data with pricing

**Patrons**
- Tier-based benefits system
- Contribution tracking
- Automatic discount calculations

### Key Functions

#### Author Operations

```clarity
(create-author-profile (display-name (string-ascii 50)) (bio (string-utf8 500)))
```
Initialize an author profile with display name and biography.

```clarity
(create-book (title (string-ascii 100)) (description (string-utf8 500)) (cover-uri (string-ascii 256)) (genre (string-ascii 50)) (total-chapters uint) (base-chapter-price uint))
```
Create a new book with specified parameters and chapter structure.

```clarity
(publish-chapter (book-id uint) (chapter-number uint) (title (string-ascii 100)) (content-hash (string-ascii 64)) (word-count uint))
```
Publish a new chapter with IPFS content hash.

```clarity
(add-co-author (book-id uint) (co-author principal) (split-percentage uint))
```
Add a collaborator with revenue sharing percentage.

#### Reader Operations

```clarity
(purchase-chapter (book-id uint) (chapter-number uint))
```
Buy access to a single chapter with patron discounts applied automatically.

```clarity
(purchase-book (book-id uint))
```
Purchase full book access (current and future chapters) with 20% discount.

```clarity
(become-patron (book-id uint) (tier uint) (contribution uint))
```
Become an early supporter with lifetime benefits. Tiers: 1 (Bronze), 2 (Silver), 3 (Gold).

#### Query Functions

```clarity
(get-book (book-id uint))
```
Retrieve complete book metadata and statistics.

```clarity
(get-chapter (book-id uint) (chapter-number uint))
```
Get chapter details including content hash and pricing.

```clarity
(has-chapter-access (reader principal) (book-id uint) (chapter-number uint))
```
Check if a reader has access to a specific chapter.

```clarity
(get-patron-status (reader principal) (book-id uint))
```
Retrieve patron tier and benefits information.

```clarity
(get-book-stats (book-id uint))
```
Get comprehensive book statistics including revenue and completion status.

```clarity
(is-chapter-early-access (book-id uint) (chapter-number uint))
```
Check if a chapter is in the 24-hour early access window.

## Economic Model

### Revenue Distribution

**Per Transaction:**
- 2% to platform treasury
- 98% to author(s)
- Automatic distribution via STX transfers

**Discount Mechanics:**
- Base chapter price set by author
- 20% discount for full book purchases
- Patron discounts (10-25%) stack on bulk discounts
- Example: Gold patron buying full book = 40% total discount

### Pricing Examples

**Scenario 1: Individual Chapter Purchase**
- Base price: 10 STX
- Platform fee: 0.2 STX
- Author receives: 9.8 STX

**Scenario 2: Full Book (10 chapters)**
- Base total: 100 STX
- Bulk discount (20%): 80 STX
- Gold patron discount (25%): 60 STX final price
- Platform fee: 1.2 STX
- Author receives: 58.8 STX

**Scenario 3: Patronage**
- Bronze tier: 50 STX contribution
- Benefits: 10% lifetime discount on all content
- Platform fee: 1 STX
- Author receives: 49 STX + ongoing sales boost

## Use Cases

### Serial Fiction Authors
Publish novels chapter-by-chapter, building audience engagement throughout the writing process. Readers become invested in the story's progression.

### Technical Writers
Release comprehensive guides incrementally, allowing readers to learn progressively while authors gather feedback.

### Academic Researchers
Publish research findings as papers are completed, with patronage funding ongoing research.

### Comics and Graphic Novels
Release pages or chapters over time, with early access for supporters and permanent digital ownership.

### Educational Content Creators
Develop course materials with paying students gaining lifetime access as content expands.

## Security Features

**Authorization Controls**
- Only authors can publish chapters for their books
- Co-author management restricted to primary author
- Admin functions limited to contract owner

**Double-Spend Prevention**
- Checks prevent multiple purchases of same content
- Early access enforcement for non-patrons
- Validation of tier levels for patronage

**Safe Payment Handling**
- All STX transfers wrapped in error handling
- Revenue distribution atomically linked to purchase
- Automatic rollback on payment failures

## Technical Specifications

**Contract Language:** Clarity (Stacks blockchain)

**Data Storage:**
- On-chain: Metadata, ownership, transactions
- Off-chain: Content via IPFS hashes

**Block Time Assumptions:**
- Early access period: 144 blocks (~24 hours)
- Based on ~10 minute Stacks block times

**Constants:**
- Platform fee: 200 basis points (2%)
- Early access duration: 144 blocks
- Patron tiers: Bronze (1), Silver (2), Gold (3)

## Deployment

The contract is designed for deployment on the Stacks mainnet or testnet. Deploy using Clarinet or the Stacks CLI:

```bash
# Using Clarinet
clarinet contract deploy philodox

# Using Stacks CLI
stx deploy_contract philodox philodox.clar
```

## Integration Guide

### Content Storage

Store chapter content on IPFS or similar decentralized storage:

```javascript
// Example IPFS integration
const contentHash = await ipfs.add(chapterContent);
await publishChapter(bookId, chapterNumber, title, contentHash, wordCount);
```

### Frontend Integration

Query book data for display:

```javascript
// Fetch book details
const book = await contract.getBook(bookId);

// Check user access
const hasAccess = await contract.hasChapterAccess(userAddress, bookId, chapterNumber);

// Get patron benefits
const patronStatus = await contract.getPatronStatus(userAddress, bookId);
```

### Purchase Flow

```javascript
// Purchase chapter with patron discount
const effectivePrice = await contract.calculateEffectivePrice(basePrice, discountPercentage);
await contract.purchaseChapter(bookId, chapterNumber);

// Become patron
await contract.becomePatron(bookId, TIER_GOLD, contributionAmount);
```

## Governance

**Platform Treasury**
The contract owner can update the treasury address for platform fee collection:

```clarity
(set-platform-treasury new-treasury-principal)
```

**Author Verification**
Contract owner can verify authentic authors to build trust:

```clarity
(verify-author author-principal)
```

## Future Enhancements

**Potential Extensions:**
- Reader reviews and ratings system
- Gift purchases for other readers
- Subscription models for prolific authors
- Multi-language support for international markets
- NFT integration for special editions
- Secondary market for book access resales
- Author collaboration discovery platform
- Advanced analytics dashboard
