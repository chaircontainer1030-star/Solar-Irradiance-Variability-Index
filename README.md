# Solar Irradiance Variability Index

## Overview

The Solar Irradiance Variability Index is a blockchain-based system designed to provide a PV (photovoltaic) revenue hedge tied to Global Horizontal Irradiance (GHI) and Direct Normal Irradiance (DNI) anomalies with cloud persistence tracking. This decentralized solution enables solar farm operators to hedge against underperformance due to adverse weather conditions and suboptimal irradiance levels.

## Problem Statement

Solar energy production is highly dependent on irradiance levels, which can fluctuate significantly due to:
- Cloud cover and atmospheric conditions
- Seasonal variations
- Geographic location factors
- Weather pattern anomalies

When actual irradiance falls below expected levels (P50-P90 bands), solar farm operators experience revenue losses that are difficult to hedge against using traditional financial instruments.

## Solution

This smart contract system provides:
1. **Real-time Irradiance Data**: Satellite-derived GHI/DNI measurements with cloud mask quality assurance
2. **Yield Modeling**: Performance Ratio (PR)-adjusted expected yield compared against measured inverter output
3. **Automated Payouts**: Trigger-based compensation when monthly irradiance/yield drops below threshold bands

## System Architecture

### Smart Contracts

#### 1. Irradiance Oracle
- Receives and validates satellite-derived GHI/DNI data
- Implements cloud mask quality assurance mechanisms
- Stores historical irradiance measurements
- Provides data access controls for authorized parties

#### 2. PV Yield Model
- Calculates PR-adjusted expected yield based on system specifications
- Compares expected yield against measured inverter output
- Tracks performance metrics over time
- Identifies underperformance conditions

#### 3. Floor Payouts
- Monitors monthly irradiance and yield against P50-P90 bands
- Automatically triggers payouts when thresholds are breached
- Manages hedge pool funds and distributions
- Provides transparent payout history

## Key Features

- **Decentralized Data Integrity**: Immutable irradiance records on blockchain
- **Automated Execution**: Smart contract-based trigger logic eliminates manual intervention
- **Transparency**: All calculations and payouts are publicly verifiable
- **Customizable Thresholds**: Configurable P50-P90 bands for different solar installations
- **Cloud Persistence Tracking**: Advanced quality metrics for reliable data

## Technical Stack

- **Blockchain**: Stacks blockchain
- **Smart Contracts**: Clarity language
- **Development Framework**: Clarinet
- **Data Sources**: Satellite-derived irradiance measurements

## Use Cases

1. **Solar Farm Operators**: Hedge against revenue loss from low irradiance periods
2. **Energy Traders**: Create financial products based on solar production variability
3. **Insurance Providers**: Offer parametric insurance products for solar installations
4. **Project Investors**: Reduce risk exposure in solar energy investments

## Getting Started

### Prerequisites

- Clarinet CLI installed
- Node.js and npm
- Basic understanding of Clarity smart contracts

### Installation

```bash
# Clone the repository
git clone https://github.com/chaircontainer1030-star/Solar-Irradiance-Variability-Index.git

# Navigate to project directory
cd Solar-Irradiance-Variability-Index

# Install dependencies
npm install

# Check contracts
clarinet check
```

### Running Tests

```bash
clarinet test
```

### Deployment

```bash
# Deploy to devnet
clarinet integrate

# Deploy to testnet/mainnet
clarinet deploy --testnet
```

## Contract Interactions

### Submitting Irradiance Data
```clarity
(contract-call? .irradiance-oracle submit-reading ghi-value dni-value cloud-mask timestamp)
```

### Checking Yield Performance
```clarity
(contract-call? .pv-yield-model calculate-performance expected-kwh actual-kwh)
```

### Claiming Payouts
```clarity
(contract-call? .floor-payouts claim-payout period-id)
```

## Data Model

### Irradiance Measurements
- GHI (W/m²): Global Horizontal Irradiance
- DNI (W/m²): Direct Normal Irradiance
- Cloud Mask: Quality assurance percentage
- Timestamp: Unix timestamp

### Performance Metrics
- Expected Yield: PR-adjusted calculated production
- Actual Yield: Measured inverter output
- Performance Ratio: Efficiency metric
- Variance: Deviation from expected values

### Payout Parameters
- P50 Band: Median expected production level
- P90 Band: Conservative expected production level
- Trigger Threshold: Minimum variance for payout activation
- Payout Multiplier: Compensation calculation factor

## Security Considerations

- Data submission requires authorized oracle role
- Payout calculations are deterministic and verifiable
- Fund management includes multi-signature controls
- Time-lock mechanisms prevent premature withdrawals

## Roadmap

- [ ] Integration with major satellite data providers
- [ ] Multi-region support for global solar installations
- [ ] Advanced ML models for yield prediction
- [ ] Mobile app for farm operators
- [ ] DeFi integrations for liquidity provision

## Contributing

Contributions are welcome! Please read our contributing guidelines and submit pull requests for review.

## License

MIT License

## Contact

For questions and support, please open an issue on GitHub.

## Acknowledgments

- Stacks Foundation for blockchain infrastructure
- Satellite data providers for irradiance measurements
- Solar industry partners for domain expertise
