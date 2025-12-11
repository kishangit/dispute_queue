# Dispute Review Queue

A Rails application for managing dispute review workflows with webhook ingestion, state machine management, and reporting capabilities.

## Features

- **Webhook Ingestion**: Accepts dispute events from external systems with idempotency and out-of-order handling
- **State Machine**: Manages dispute lifecycle with controlled transitions (open → needs_evidence → awaiting_decision → won/lost)
- **Role-Based Access Control**: Three user roles (read_only, reviewer, admin) with appropriate permissions
- **Evidence Management**: Upload files (JPG, PNG, PDF) and attach notes to disputes with Active Storage
- **Audit Trail**: Complete history of all actions on disputes
- **Reporting**: Daily dispute volume and time-to-decision analytics
- **Time Zone Support**: User-specific time zones for accurate reporting

## Requirements

- Ruby 3.4.4
- Rails 8.x
- PostgreSQL 12+
- Redis 6+ (for Sidekiq)
- Node.js (for Tailwind CSS)

## Setup

### Quick Setup with bin/setup

For a complete automated setup:

```bash
bin/setup
```

This will:

1. **Install dependencies** - Runs `bundle install` if needed
2. **Prepare database** - Creates, loads schema, and runs migrations
3. **Seed default users** - Creates admin, reviewer, and read-only users (from `db/seeds.rb`)
4. **Check Redis/Sidekiq connectivity** - Verifies Redis is running and Sidekiq can connect
5. **Seed sample data** - Generates sample charges, disputes, evidence, and case actions (by default)
6. **Clean logs and temp files** - Removes old logs and temporary files

Options:

- `bin/setup --no-seed` - Skip sample data generation
- `bin/setup --reset` - Reset database before setup (drops and recreates)

After setup, start the development server:

```bash
bin/dev
```

This starts Rails server, Tailwind CSS watcher, and Sidekiq worker.

The application will be available at `http://localhost:3000`.

**Default login credentials:**

- **Admin**: `admin@example.com` / `password123`
- **Reviewer**: `reviewer@example.com` / `password123`
- **Read Only**: `readonly@example.com` / `password123`

### Docker Setup

For a containerized development environment:

```bash
# Build and start all services (PostgreSQL, Redis, and Rails)
docker-compose up -d

# Access the Rails container
docker-compose exec web bash

# Inside the container, run setup
bin/setup

# Start the development server
bin/dev
```

The application will be available at `http://localhost:3000`.

**Default login credentials:**

- **Admin**: `admin@example.com` / `password123`
- **Reviewer**: `reviewer@example.com` / `password123`
- **Read Only**: `readonly@example.com` / `password123`

**Docker Services:**

- `web` - Rails application (port 3000)
- `db` - PostgreSQL database
- `redis` - Redis server for Sidekiq

**Useful Docker Commands:**

```bash
# Stop all services
docker-compose down

# Stop and remove volumes (clean slate)
docker-compose down -v

# View logs
docker-compose logs -f web

# Rebuild containers after Gemfile changes
docker-compose build web
```

**Access the application:**

- Application: http://localhost:3000
- Sidekiq UI: http://localhost:3000/sidekiq (admin only)

## User Management

### Creating Users via Rake Task

```bash
# Create an admin user
rake users:create[admin@example.com,SecurePass123,admin,America/New_York]

# Create a reviewer user
rake users:create[reviewer@example.com,SecurePass123,reviewer,Europe/London]

# Create a read-only user
rake users:create[readonly@example.com,SecurePass123,read_only,UTC]
```

**Arguments:**

- `email` - User's email address (required)
- `password` - User's password (required)
- `role` - One of: `read_only`, `reviewer`, `admin` (required)
- `time_zone` - Time zone identifier (optional, defaults to UTC)

**Valid Roles:**

- `read_only`: Can only view disputes (no modifications)
- `reviewer`: Can view and modify disputes (transition states, manage evidence)
- `admin`: Full access including reports and system administration

## Webhook Posting

The application accepts webhook events at `POST /webhooks/disputes`. You can use the provided scripts to test webhook functionality.

### Using the Ruby Script

```bash
# If you are running project with docker then first attach the terminal to docker using below command
# docker-compose exec web bash

# Post a dispute.opened event
ruby scripts/post_webhook.rb opened

# Post a dispute.updated event
ruby scripts/post_webhook.rb updated

# Post a dispute.closed event (won)
ruby scripts/post_webhook.rb closed won

# Post a dispute.closed event (lost)
ruby scripts/post_webhook.rb closed lost

# Post with custom values
ruby scripts/post_webhook.rb opened charge_123 dispute_456 10000 USD
```

### Using curl

```bash
# Post a dispute.opened event
curl -X POST http://localhost:3000/webhooks/disputes \
  -H "Content-Type: application/json" \
  -d '{
    "charge_external_id": "charge_123",
    "dispute_external_id": "dispute_456",
    "amount": 5000,
    "currency": "USD",
    "status": "open",
    "event_type": "dispute.opened",
    "occurred_at": "2025-12-11T12:00:00Z"
  }'
```

### Webhook Payload Format

All webhook events require the following fields:

- `charge_external_id` (string, required): External identifier for the charge
- `dispute_external_id` (string, required): External identifier for the dispute
- `amount` (integer, required): Amount in cents (must be positive)
- `currency` (string, required): 3-letter uppercase currency code (e.g., "USD")
- `status` (string, required): One of: `open`, `needs_evidence`, `awaiting_decision`, `won`, `lost`
- `event_type` (string, required): One of: `dispute.opened`, `dispute.updated`, `dispute.closed`
- `occurred_at` (string, required): ISO8601 timestamp

### Environment Variables

- `WEBHOOK_URL`: Override the default webhook URL (default: `http://localhost:3000/webhooks/disputes`)

## Sample Data

Generate sample data for testing:

```bash
# If you have used bin/setup than this is already executed(You can run it if you want to generate more data)
rake sample_data:generate
```

This creates:

- 10 charges with random amounts
- 10 disputes in various states (open, needs_evidence, awaiting_decision, won, lost)
- Evidence and case actions for testing

## Evidence Management

### File Uploads

The application supports uploading evidence files to disputes:

- **Supported formats**: JPG, PNG, PDF
- **Maximum file size**: 10MB
- **Storage**: Files are stored using Active Storage (local filesystem by default, configurable for cloud storage)
- **Access**: Only reviewers and admins can upload files and manage evidence

### Adding Evidence

1. Navigate to a dispute detail page
2. Select "File" or "Note" from the evidence type dropdown
3. For files: Upload a file (JPG, PNG, or PDF) and optionally add a note
4. For notes: Enter a note in the text area
5. Click "Add Evidence"

Uploaded files can be downloaded by clicking on the file name in the evidence list.

## Key Decisions & Tradeoffs

### Idempotency Strategy

**Decision**: Use `external_id` + `event_type` + `occurred_at` as composite key for idempotency.

**Implementation**: The `WebhookEvent` model stores each unique event, preventing duplicate processing. Events are identified by the combination of dispute external ID, event type, and timestamp.

**Tradeoff**: Requires accurate timestamps from external systems. If timestamps are not unique, duplicate events may be processed.

### Out-of-Order Event Handling

**Decision**: Always accept the latest `occurred_at` timestamp for status updates.

**Implementation**: The system compares `occurred_at` timestamps and only processes events that are newer than the last processed event for a dispute.

**Tradeoff**: Older events are silently ignored. This assumes external systems send events in order, with occasional delays. For systems with frequent out-of-order events, a more sophisticated queueing mechanism might be needed.

### State Machine Design

**Decision**: Custom service class (`DisputeStateMachine`) instead of a gem like `aasm`.

**Implementation**: Simple state machine with explicit transition rules defined in a service class. States: `open`, `needs_evidence`, `awaiting_decision`, `won`, `lost`.

**Tradeoff**: More code to maintain, but provides full control and avoids external dependencies. Easier to understand and customize for specific business rules.

### Money Storage

**Decision**: Store amounts as integer cents, display as dollars.

**Implementation**: All monetary values are stored as `amount_cents` (integer) in the database. Display methods convert to dollars for presentation.

**Tradeoff**: Avoids floating-point precision issues, but requires conversion logic throughout the application. Standard practice for financial applications.

### Time Zone Handling

**Decision**: Store UTC in database, convert at query/display boundaries.

**Implementation**: All timestamps stored in UTC. User's time zone preference stored in `users.time_zone`. Reports and displays convert to user's time zone using `Time.zone`.

**Tradeoff**: Consistent storage format, but requires careful time zone handling in queries and displays. Users must have correct time zone set.

### Evidence Files

**Decision**: Use Active Storage for file uploads with JSONB metadata for notes.

**Implementation**: Evidence model uses Active Storage (`has_one_attached :file`) to store uploaded files. Files are validated for type (JPG, PNG, PDF only) and size (max 10MB). Notes are stored in JSONB `metadata` field. Files are stored locally using Active Storage's disk service (configurable for cloud storage).

**Tradeoff**: Provides built-in file management features (upload, download, validation) with Active Storage. Files are stored separately from the database, which is better for large files but requires proper backup strategies for file storage.

### JSONB Usage

**Decision**: Use JSONB for flexible data storage (webhook payloads, evidence metadata).

**Implementation**: `disputes.external_payload`, `evidences.metadata`, and `case_actions.details` use JSONB for storing flexible, schema-less data.

**Tradeoff**: Provides flexibility but makes querying and validation more complex. No schema enforcement at the database level.

## Architecture

### Models

- **Charge**: Represents a financial transaction that can be disputed
- **Dispute**: Core model for dispute management with state machine
- **CaseAction**: Audit log for all actions on disputes
- **Evidence**: Files (via Active Storage) and notes attached to disputes
- **User**: Authentication and authorization (Devise)
- **WebhookEvent**: Records of all webhook events for idempotency

### Services

- **DisputeStateMachine**: Defines valid states and transitions
- **DisputeTransitionService**: Orchestrates state changes with validation
- **WebhookValidator**: Validates webhook payload schema

### Background Jobs

- **WebhookProcessingJob**: Processes webhook events asynchronously with idempotency checks

## Testing

### Running Tests

```bash
bundle exec rspec
```

### Test Coverage

- Model tests: Dispute state transitions
- Job tests: Webhook processing idempotency
- Controller tests: Authorization

### CI/CD Pipeline

The project includes a GitHub Actions CI/CD pipeline (`.github/workflows/ci.yml`) that automatically runs:

- **JavaScript dependency security scan** - Scans for vulnerabilities in JavaScript dependencies
- **RSpec test suite** - Runs all RSpec tests on PostgreSQL database
- **System tests** - Runs RSpec system tests (if present)

The pipeline triggers on:

- Pull requests
- Pushes to the `main` branch

All tests must pass before merging pull requests.

## Deployment

### Environment Variables

- `DATABASE_URL`: PostgreSQL connection string
- `REDIS_URL`: Redis connection string (default: `redis://localhost:6379/0`)
- `RAILS_MASTER_KEY`: Rails master key for encrypted credentials

### Production Considerations

- Ensure Redis is running and accessible
- Configure Sidekiq to run as a separate process or use a process manager
- Set up proper authentication for webhook endpoints (API keys, basic auth, etc.)
- Configure file storage for evidence (local filesystem or cloud storage)
- Set up monitoring for Sidekiq jobs and webhook processing

## License

[Add your license here]
