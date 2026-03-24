# Offline-first Sync Queue

## Overview
A Flutter application demonstrating offline-first architecture with sync queue implementation.

## Features
- ✅ Offline-first reads with Hive local storage
- ✅ Queue-based sync for offline writes
- ✅ Idempotent operations with retry mechanism
- ✅ Last-Write-Wins conflict resolution
- ✅ Persistent queue across app restarts
- ✅ Sync status observability

## Tech Stack
- Flutter 3.x
- Hive for local storage
- Firebase Firestore as backend
- Riverpod for state management
- Connectivity Plus for network detection

## Setup Instructions

### Prerequisites
- Flutter SDK (3.0+)
- Firebase account
- Android Studio / VS Code

### Installation
1. Clone the repository
```bash
git clone https://github.com/yourusername/offline-sync-queue.git
cd offline-sync-queue