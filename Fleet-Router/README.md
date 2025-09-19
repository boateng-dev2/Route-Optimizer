# Fleet Routing Smart Contract

A comprehensive Clarity smart contract for managing vehicle fleets, routes, and drivers on the Stacks blockchain.

## Overview

This smart contract provides a complete solution for fleet management operations, including vehicle registration, driver management, route planning, and real-time tracking. It's designed for logistics companies, delivery services, and any organization that needs to manage vehicle fleets efficiently.

## Features

### Vehicle Management
- Register and track vehicles with detailed information
- Monitor vehicle status (Available, In Transit, Maintenance, Out of Service)
- Real-time location tracking
- Fuel level and mileage monitoring
- Maintenance scheduling

### Driver Management
- Driver registration and profile management
- Driver status tracking (Available, On Route, Off Duty)
- Performance metrics and rating system
- License and contact information storage

### Route Management
- Dynamic route creation and planning
- Waypoint management (up to 10 waypoints per route)
- Route status tracking (Planned, In Progress, Completed, Cancelled)
- Distance calculation and time estimation
- Priority-based route scheduling

### Fleet Analytics
- Comprehensive fleet statistics
- Total distance tracking
- Fuel cost monitoring
- Route completion metrics
- Vehicle utilization analytics

## Contract Constants

### Error Codes
- `ERR_UNAUTHORIZED (100)` - Unauthorized access attempt
- `ERR_NOT_FOUND (101)` - Resource not found
- `ERR_INVALID_INPUT (102)` - Invalid input parameters
- `ERR_ALREADY_EXISTS (103)` - Resource already exists
- `ERR_VEHICLE_UNAVAILABLE (104)` - Vehicle not available
- `ERR_DRIVER_UNAVAILABLE (105)` - Driver not available
- `ERR_ROUTE_IN_PROGRESS (106)` - Route currently in progress
- `ERR_INSUFFICIENT_CAPACITY (107)` - Insufficient vehicle capacity
- `ERR_INVALID_STATUS (108)` - Invalid status value

### Status Constants
#### Vehicle Status
- `VEHICLE_AVAILABLE (1)` - Vehicle ready for assignment
- `VEHICLE_IN_TRANSIT (2)` - Vehicle currently on route
- `VEHICLE_MAINTENANCE (3)` - Vehicle under maintenance
- `VEHICLE_OUT_OF_SERVICE (4)` - Vehicle temporarily unavailable

#### Route Status
- `ROUTE_PLANNED (1)` - Route created but not started
- `ROUTE_IN_PROGRESS (2)` - Route currently being executed
- `ROUTE_COMPLETED (3)` - Route successfully completed
- `ROUTE_CANCELLED (4)` - Route cancelled

#### Driver Status
- `DRIVER_AVAILABLE (1)` - Driver ready for assignment
- `DRIVER_ON_ROUTE (2)` - Driver currently on route
- `DRIVER_OFF_DUTY (3)` - Driver not available

## Data Structures

### Vehicle
```clarity
{
  license-plate: (string-ascii 20),
  capacity: uint,
  vehicle-type: (string-ascii 50),
  status: uint,
  current-location: {lat: int, lng: int},
  fuel-level: uint,
  mileage: uint,
  last-maintenance: uint,
  assigned-driver: (optional uint)
}
```

### Driver
```clarity
{
  name: (string-ascii 100),
  license-number: (string-ascii 50),
  phone: (string-ascii 20),
  status: uint,
  assigned-vehicle: (optional uint),
  total-routes: uint,
  rating: uint
}
```

### Route
```clarity
{
  vehicle-id: uint,
  driver-id: uint,
  origin: {lat: int, lng: int, address: (string-ascii 200)},
  destination: {lat: int, lng: int, address: (string-ascii 200)},
  waypoints: (list 10 {lat: int, lng: int, address: (string-ascii 200)}),
  status: uint,
  distance: uint,
  estimated-time: uint,
  actual-time: (optional uint),
  fuel-cost: uint,
  cargo-weight: uint,
  priority: uint,
  created-at: uint,
  started-at: (optional uint),
  completed-at: (optional uint)
}
```

## Core Functions

### Contract Management
- `pause-contract()` - Pause all contract operations (owner only)
- `unpause-contract()` - Resume contract operations (owner only)

### Vehicle Operations
- `register-vehicle(license-plate, capacity, vehicle-type, lat, lng)` - Register a new vehicle
- `update-vehicle-status(vehicle-id, new-status)` - Update vehicle status
- `update-vehicle-location(vehicle-id, lat, lng)` - Update vehicle GPS coordinates

### Driver Operations
- `register-driver(name, license-number, phone)` - Register a new driver
- `update-driver-status(driver-id, new-status)` - Update driver availability
- `assign-driver-to-vehicle(driver-id, vehicle-id)` - Assign driver to specific vehicle

### Route Operations
- `create-route(vehicle-id, driver-id, origin-coords, dest-coords, cargo-weight, priority)` - Create new route
- `start-route(route-id)` - Begin route execution
- `complete-route(route-id, actual-time)` - Mark route as completed
- `cancel-route(route-id)` - Cancel planned or in-progress route
- `add-waypoint(route-id, lat, lng, address)` - Add waypoint to planned route

### Emergency Functions
- `emergency-stop-all-routes()` - Emergency stop for all active routes

## Read-Only Functions

### Data Retrieval
- `get-vehicle(vehicle-id)` - Retrieve vehicle information
- `get-driver(driver-id)` - Retrieve driver information
- `get-route(route-id)` - Retrieve route details
- `get-vehicle-owner(vehicle-id)` - Get vehicle owner address
- `get-driver-employer(driver-id)` - Get driver employer address
- `get-active-route(vehicle-id)` - Get active route for vehicle

### Analytics
- `get-fleet-stats(owner)` - Retrieve comprehensive fleet statistics
- `get-available-vehicles-count(owner)` - Count available vehicles
- `is-contract-paused()` - Check contract status

## Security Features

- Owner-based access control for vehicles and drivers
- Contract pause functionality for emergency situations
- Input validation for all parameters
- Status-based operation restrictions
- Coordinate validation for GPS data

## Coordinate System

The contract uses a scaled integer coordinate system where:
- Latitude: -90,000,000 to 90,000,000 (representing -90.0 to 90.0 degrees)
- Longitude: -180,000,000 to 180,000,000 (representing -180.0 to 180.0 degrees)

This provides precision to approximately 0.1 meter accuracy.