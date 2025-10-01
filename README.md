# Smart Grocery List

An intelligent grocery management Stacks smart contract project built with Clarinet. This system automates grocery list generation based on eating habits, meal planning, and inventory tracking. The repository contains two Clarity contracts designed for simplicity, efficiency, and comprehensive grocery management.

## Overview

The project consists of:

- meal-planner: Manages meal recipes, ingredient requirements, and automated shopping list generation based on planned meals.
- inventory-tracker: Tracks pantry items, expiration dates, quantities, and provides alerts for low stock and expired items.

No cross-contract calls are used to maintain simplicity and independence. Each contract can be deployed and operated separately.

## Features

- Create and manage meal recipes with ingredient lists and serving sizes
- Generate automated shopping lists based on planned meals
- Track pantry inventory with quantities, expiration dates, and categories
- Low stock alerts and expiration notifications
- Meal history tracking and favorite recipe management
- Inventory consumption tracking and usage patterns

## Project Structure

- Clarinet.toml: Clarinet configuration
- contracts/: Clarity source files (added on the development branch)
- tests/: Test scaffolding
- settings/: Network configurations for Devnet/Testnet/Mainnet
- package.json: JavaScript tooling for Clarinet/Vitest

## Branching Strategy

- main: Initialization only (Clarinet project files and this README). No contracts are committed on main.
- development: Active development. Contracts and additional docs (e.g., PR-DETAILS.md) are added and iterated here.

## Development

Prerequisites:
- Node.js and npm
- Clarinet (https://docs.hiro.so/clarinet)
- GitHub CLI (gh)

Install dependencies:

```bash
npm install
```

Run checks:

```bash
clarinet check
```

## Contracts

- meal-planner.clar: Handles meal recipes, ingredient management, and shopping list generation.
- inventory-tracker.clar: Manages pantry inventory, expiration tracking, and stock alerts.

Both are pure Clarity with no cross-contract calls or trait references.

## Security and Simplicity

- Only essential state and functions are included
- Public entrypoints validate user input and ensure safe updates
- Uses principal-based authorization and append-only data patterns where appropriate
- Comprehensive input validation and error handling

## License

MIT