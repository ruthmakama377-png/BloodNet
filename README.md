
## Overview

BloodNet is a comprehensive blockchain-based solution for tracking blood donations from collection to transfusion. It ensures transparency, traceability, and integrity throughout the entire blood supply chain, helping hospitals, blood banks, and medical facilities maintain accurate records and improve patient safety.

## Features

### Core Functionality
- **Donation Registration**: Register new blood donations with donor information and blood type
- **Supply Chain Tracking**: Track blood units through collection, testing, processing, and distribution
- **Quality Assurance**: Record test results and quality metrics for each blood unit
- **Inventory Management**: Real-time tracking of blood unit status and location
- **Expiration Monitoring**: Automatic tracking of blood unit expiration dates
- **Distribution Tracking**: Monitor blood unit allocation and usage

### Key Benefits
- **Transparency**: Complete visibility of blood unit journey
- **Traceability**: Immutable records from donor to recipient
- **Safety**: Comprehensive testing and quality tracking
- **Efficiency**: Streamlined inventory management
- **Compliance**: Regulatory compliance through detailed record-keeping

## System Architecture

### Smart Contract: `blood-tracker.clar`
The main contract manages all blood unit operations including:
- Donation registration and tracking
- Status updates throughout the supply chain
- Quality assurance and testing records
- Distribution and allocation management
- Emergency recalls and alerts

### Data Structures
- **BloodUnit**: Core data structure containing donor info, blood type, status, and metadata
- **TestResults**: Laboratory test results and quality metrics
- **LocationHistory**: Complete chain of custody tracking
- **DistributionRecord**: Final allocation and usage information

## Usage

### For Blood Banks
1. Register new donations using `register-donation`
2. Update unit status as it moves through processing
3. Record test results and quality metrics
4. Manage inventory and track expiration dates

### For Hospitals
1. Search available blood units by type and location
2. Request blood unit allocation
3. Confirm receipt and usage
4. Report any adverse events or issues

### For Regulators
1. Monitor compliance across the network
2. Audit complete supply chain records
3. Investigate incidents and recalls
4. Generate regulatory reports

## Development

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet)
- Node.js (for testing framework)
- Stacks CLI (optional, for deployment)

### Setup
```bash
cd BloodNet
clarinet check
clarinet test
```

### Testing
```bash
npm test
# or
clarinet test
```

### Deployment
```bash
clarinet deploy --network testnet
```

## Contract Functions

### Core Functions
- `register-donation`: Register a new blood donation
- `update-status`: Update blood unit status in supply chain
- `record-test-results`: Store laboratory test results
- `allocate-unit`: Allocate blood unit to hospital/recipient
- `confirm-usage`: Confirm blood unit has been used
- `initiate-recall`: Emergency recall of blood units

### Read-Only Functions
- `get-blood-unit`: Retrieve blood unit information
- `get-units-by-type`: Search units by blood type
- `get-units-by-status`: Filter units by current status
- `get-expiring-units`: Get units nearing expiration
- `verify-chain-of-custody`: Verify complete unit history

## Data Privacy

BloodNet is designed with privacy in mind:
- Donor personal information is hashed and encrypted
- Only authorized parties can access sensitive data
- Public functions provide necessary transparency without compromising privacy
- Compliance with HIPAA and other healthcare regulations

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests for new functionality
5. Ensure `clarinet check` passes
6. Submit a pull request

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Support

For support and questions:
- Create an issue in the GitHub repository
- Contact the development team
- Check the documentation for common solutions

## Roadmap

- [ ] Multi-hospital network integration
- [ ] Mobile app for donors and staff
- [ ] AI-powered demand forecasting
- [ ] Integration with medical devices
- [ ] Advanced analytics dashboard
- [ ] Cross-border donation tracking

---

**BloodNet** - Saving lives through blockchain transparency and traceability.