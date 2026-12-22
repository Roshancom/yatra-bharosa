# Yatra Bharosa - Project Instructions

## Project Overview

Yatra Bharosa is an offline-first Android travel safety
application designed primarily for road travellers in Nepal.

Its purpose is to improve travel safety through GPS tracking,
family location sharing, offline location storage and
emergency assistance.

## Technology Stack

- Flutter and Dart
- Riverpod for state management
- Supabase for backend services
- PostgreSQL for database
- Supabase Auth for authentication
- Supabase Realtime for live updates
- OpenStreetMap with flutter_map
- Drift and SQLite for offline storage
- Firebase Cloud Messaging for notifications

## Architecture

Use clean architecture with clear separation of:

- Presentation layer
- Domain layer
- Data layer
- Backend services

Keep UI, business logic, database operations and API
communication separate.

## Development Rules

1. Never generate dummy functionality for production features.
2. Never hardcode user data or GPS coordinates.
3. Never expose secret keys in Flutter source code.
4. Use database migrations for schema changes.
5. Enable and test Row Level Security policies.
6. Implement proper error and loading states.
7. Implement offline-first data synchronization.
8. Never overwrite existing working features without approval.
9. Write maintainable, reusable and documented code.
10. Test every feature before moving to the next phase.

## Location Tracking

- Support foreground and background tracking.
- Store location points locally when offline.
- Synchronize pending points when connectivity returns.
- Preserve timestamps and chronological ordering.
- Show last synchronized time to family members.
- Respect Android permissions and user consent.
- Prevent duplicate location uploads.

## Security

- Authenticate every protected request.
- Users can only access their own private data.
- Family members can only access trips explicitly shared
  with them.
- SOS and location sharing must follow permission rules.
- Never expose Supabase service-role keys in the app.

## Working Process

Before implementing a feature:

1. Inspect the existing project.
2. Explain the implementation plan.
3. Identify files that need modification.
4. Identify database changes and dependencies.
5. Implement the feature.
6. Run tests and static analysis.
7. Report completed work and remaining issues.

Do not proceed to unrelated features until the current
feature works correctly.
