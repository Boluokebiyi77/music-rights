# Music Rights Licensing Exchange - Digital Rights Trading

A blockchain-based smart contract for trading music rights and licensing agreements with transparent fee management.

## Features

- **License Registration**: Rights holders can register music licenses for sale
- **Direct Purchase**: Licensees can acquire licenses at listed prices
- **Agreement System**: Licensees can submit time-limited licensing agreements
- **Rights Holder History**: Track sales, earnings, and active licenses
- **Licensing Fees**: Configurable platform fees (0-10%)
- **Escrow Protection**: Secure fund handling for all transactions

## Contract Functions

### Public Functions

- `register-music-license`: Add music license to exchange
- `purchase-music-license`: Buy license at listed price
- `submit-licensee-agreement`: Place time-limited licensing agreement
- `accept-licensee-agreement`: Accept licensee's agreement
- `unregister-music-license`: Remove license from exchange
- `reclaim-expired-licensee-agreement`: Retrieve expired agreement funds
- `update-licensing-fee`: Admin fee adjustment

### Read-Only Functions

- `get-music-license`: Retrieve license details
- `get-licensee-agreement`: Check agreement information
- `get-rights-holder-history`: View rights holder statistics
- `get-licensing-fee`: Current fee percentage
- `get-exchange-volume`: Total transaction volume
- `calculate-licensing-fee`: Preview fee split

## Security Features

- Comprehensive input validation
- Ownership verification
- Self-transaction prevention
- Escrow-based fund protection
- Expiration-based agreement management
- Admin-only configuration

## Error Codes

- `5001`: Permission denied
- `5002`: License not found
- `5003`: Duplicate license
- `5004`: Insufficient funds
- `5005`: Invalid amount
- `5006`: Self-transaction blocked
- `5007`: Rights holder mismatch
- `5008`: Invalid parameters
- `5009`: License expired
- `5010`: License inactive
