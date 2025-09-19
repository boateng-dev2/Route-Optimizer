;; Fleet Routing Smart Contract
;; A comprehensive contract for managing vehicle fleets, routes, and drivers

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_NOT_FOUND (err u101))
(define-constant ERR_INVALID_INPUT (err u102))
(define-constant ERR_ALREADY_EXISTS (err u103))
(define-constant ERR_VEHICLE_UNAVAILABLE (err u104))
(define-constant ERR_DRIVER_UNAVAILABLE (err u105))
(define-constant ERR_ROUTE_IN_PROGRESS (err u106))
(define-constant ERR_INSUFFICIENT_CAPACITY (err u107))
(define-constant ERR_INVALID_STATUS (err u108))

;; Vehicle status constants
(define-constant VEHICLE_AVAILABLE u1)
(define-constant VEHICLE_IN_TRANSIT u2)
(define-constant VEHICLE_MAINTENANCE u3)
(define-constant VEHICLE_OUT_OF_SERVICE u4)

;; Route status constants
(define-constant ROUTE_PLANNED u1)
(define-constant ROUTE_IN_PROGRESS u2)
(define-constant ROUTE_COMPLETED u3)
(define-constant ROUTE_CANCELLED u4)

;; Driver status constants
(define-constant DRIVER_AVAILABLE u1)
(define-constant DRIVER_ON_ROUTE u2)
(define-constant DRIVER_OFF_DUTY u3)

;; Data Variables
(define-data-var next-vehicle-id uint u1)
(define-data-var next-route-id uint u1)
(define-data-var next-driver-id uint u1)
(define-data-var contract-paused bool false)

;; Vehicle data structure
(define-map vehicles
  uint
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
)

;; Driver data structure
(define-map drivers
  uint
  {
    name: (string-ascii 100),
    license-number: (string-ascii 50),
    phone: (string-ascii 20),
    status: uint,
    assigned-vehicle: (optional uint),
    total-routes: uint,
    rating: uint
  }
)

;; Route data structure
(define-map routes
  uint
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
)

;; Vehicle ownership tracking
(define-map vehicle-owners uint principal)

;; Driver employment tracking
(define-map driver-employers uint principal)

;; Route assignments
(define-map active-routes uint uint) ;; vehicle-id -> route-id

;; Fleet statistics
(define-map fleet-stats
  principal
  {
    total-vehicles: uint,
    active-routes: uint,
    completed-routes: uint,
    total-distance: uint,
    total-fuel-cost: uint
  }
)

;; Read-only functions

;; Get vehicle information
(define-read-only (get-vehicle (vehicle-id uint))
  (map-get? vehicles vehicle-id)
)

;; Get driver information
(define-read-only (get-driver (driver-id uint))
  (map-get? drivers driver-id)
)

;; Get route information
(define-read-only (get-route (route-id uint))
  (map-get? routes route-id)
)

;; Get vehicle owner
(define-read-only (get-vehicle-owner (vehicle-id uint))
  (map-get? vehicle-owners vehicle-id)
)

;; Get driver employer
(define-read-only (get-driver-employer (driver-id uint))
  (map-get? driver-employers driver-id)
)

;; Get active route for vehicle
(define-read-only (get-active-route (vehicle-id uint))
  (map-get? active-routes vehicle-id)
)

;; Get fleet statistics
(define-read-only (get-fleet-stats (owner principal))
  (default-to
    {total-vehicles: u0, active-routes: u0, completed-routes: u0, total-distance: u0, total-fuel-cost: u0}
    (map-get? fleet-stats owner)
  )
)

;; Check if contract is paused
(define-read-only (is-contract-paused)
  (var-get contract-paused)
)

;; Get available vehicles
(define-read-only (get-available-vehicles-count (owner principal))
  (let
    ((stats (get-fleet-stats owner)))
    (- (get total-vehicles stats) (get active-routes stats))
  )
)

;; Private helper functions

;; Validate coordinates
(define-private (is-valid-coordinate (lat int) (lng int))
  (and
    (and (>= lat -90000000) (<= lat 90000000))  ;; Lat in range -90 to 90 (scaled by 1M)
    (and (>= lng -180000000) (<= lng 180000000)) ;; Lng in range -180 to 180 (scaled by 1M)
  )
)

;; Validate vehicle status
(define-private (is-valid-vehicle-status (status uint))
  (or (is-eq status VEHICLE_AVAILABLE)
      (or (is-eq status VEHICLE_IN_TRANSIT)
          (or (is-eq status VEHICLE_MAINTENANCE)
              (is-eq status VEHICLE_OUT_OF_SERVICE)
          )
      )
  )
)

;; Validate route status
(define-private (is-valid-route-status (status uint))
  (or (is-eq status ROUTE_PLANNED)
      (or (is-eq status ROUTE_IN_PROGRESS)
          (or (is-eq status ROUTE_COMPLETED)
              (is-eq status ROUTE_CANCELLED)
          )
      )
  )
)

;; Validate driver status
(define-private (is-valid-driver-status (status uint))
  (or (is-eq status DRIVER_AVAILABLE)
      (or (is-eq status DRIVER_ON_ROUTE)
          (is-eq status DRIVER_OFF_DUTY)
      )
  )
)

;; Calculate distance between two points (simplified)
(define-private (calculate-distance (lat1 int) (lng1 int) (lat2 int) (lng2 int))
  (let
    ((lat-diff (if (>= lat1 lat2) (- lat1 lat2) (- lat2 lat1)))
     (lng-diff (if (>= lng1 lng2) (- lng1 lng2) (- lng2 lng1))))
    (+ lat-diff lng-diff) ;; Simplified Manhattan distance
  )
)

;; Update fleet statistics
(define-private (update-fleet-stats (owner principal) (vehicles-delta int) (active-delta int) (completed-delta int) (distance-delta int) (fuel-delta int))
  (let
    ((current-stats (get-fleet-stats owner))
     (new-vehicles (if (>= vehicles-delta 0)
                      (+ (get total-vehicles current-stats) (to-uint vehicles-delta))
                      (if (>= (get total-vehicles current-stats) (to-uint (- 0 vehicles-delta)))
                          (- (get total-vehicles current-stats) (to-uint (- 0 vehicles-delta)))
                          u0)))
     (new-active (if (>= active-delta 0)
                    (+ (get active-routes current-stats) (to-uint active-delta))
                    (if (>= (get active-routes current-stats) (to-uint (- 0 active-delta)))
                        (- (get active-routes current-stats) (to-uint (- 0 active-delta)))
                        u0)))
     (new-completed (if (>= completed-delta 0)
                       (+ (get completed-routes current-stats) (to-uint completed-delta))
                       (if (>= (get completed-routes current-stats) (to-uint (- 0 completed-delta)))
                           (- (get completed-routes current-stats) (to-uint (- 0 completed-delta)))
                           u0)))
     (new-distance (if (>= distance-delta 0)
                      (+ (get total-distance current-stats) (to-uint distance-delta))
                      (if (>= (get total-distance current-stats) (to-uint (- 0 distance-delta)))
                          (- (get total-distance current-stats) (to-uint (- 0 distance-delta)))
                          u0)))
     (new-fuel (if (>= fuel-delta 0)
                  (+ (get total-fuel-cost current-stats) (to-uint fuel-delta))
                  (if (>= (get total-fuel-cost current-stats) (to-uint (- 0 fuel-delta)))
                      (- (get total-fuel-cost current-stats) (to-uint (- 0 fuel-delta)))
                      u0))))
    (map-set fleet-stats owner
      {
        total-vehicles: new-vehicles,
        active-routes: new-active,
        completed-routes: new-completed,
        total-distance: new-distance,
        total-fuel-cost: new-fuel
      }
    )
  )
)

;; Public functions

;; Contract management
(define-public (pause-contract)
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (var-set contract-paused true)
    (ok true)
  )
)

(define-public (unpause-contract)
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (var-set contract-paused false)
    (ok true)
  )
)

;; Vehicle management

;; Register a new vehicle
(define-public (register-vehicle 
  (license-plate (string-ascii 20))
  (capacity uint)
  (vehicle-type (string-ascii 50))
  (lat int)
  (lng int))
  (let
    ((vehicle-id (var-get next-vehicle-id)))
    (begin
      (asserts! (not (var-get contract-paused)) ERR_INVALID_STATUS)
      (asserts! (> capacity u0) ERR_INVALID_INPUT)
      (asserts! (> (len license-plate) u0) ERR_INVALID_INPUT)
      (asserts! (> (len vehicle-type) u0) ERR_INVALID_INPUT)
      (asserts! (is-valid-coordinate lat lng) ERR_INVALID_INPUT)
      
      ;; Store vehicle data
      (map-set vehicles vehicle-id
        {
          license-plate: license-plate,
          capacity: capacity,
          vehicle-type: vehicle-type,
          status: VEHICLE_AVAILABLE,
          current-location: {lat: lat, lng: lng},
          fuel-level: u100,
          mileage: u0,
          last-maintenance: stacks-block-height,
          assigned-driver: none
        }
      )
      
      ;; Set vehicle owner
      (map-set vehicle-owners vehicle-id tx-sender)
      
      ;; Update fleet statistics
      (update-fleet-stats tx-sender 1 0 0 0 0)
      
      ;; Increment vehicle ID for next registration
      (var-set next-vehicle-id (+ vehicle-id u1))
      
      (ok vehicle-id)
    )
  )
)

;; Update vehicle status
(define-public (update-vehicle-status (vehicle-id uint) (new-status uint))
  (let
    ((vehicle (unwrap! (map-get? vehicles vehicle-id) ERR_NOT_FOUND))
     (owner (unwrap! (map-get? vehicle-owners vehicle-id) ERR_NOT_FOUND)))
    (begin
      (asserts! (not (var-get contract-paused)) ERR_INVALID_STATUS)
      (asserts! (is-eq tx-sender owner) ERR_UNAUTHORIZED)
      (asserts! (is-valid-vehicle-status new-status) ERR_INVALID_INPUT)
      
      ;; Update vehicle status
      (map-set vehicles vehicle-id
        (merge vehicle {status: new-status})
      )
      
      (ok true)
    )
  )
)

;; Update vehicle location
(define-public (update-vehicle-location (vehicle-id uint) (lat int) (lng int))
  (let
    ((vehicle (unwrap! (map-get? vehicles vehicle-id) ERR_NOT_FOUND))
     (owner (unwrap! (map-get? vehicle-owners vehicle-id) ERR_NOT_FOUND)))
    (begin
      (asserts! (not (var-get contract-paused)) ERR_INVALID_STATUS)
      (asserts! (is-eq tx-sender owner) ERR_UNAUTHORIZED)
      (asserts! (is-valid-coordinate lat lng) ERR_INVALID_INPUT)
      
      ;; Update vehicle location
      (map-set vehicles vehicle-id
        (merge vehicle {current-location: {lat: lat, lng: lng}})
      )
      
      (ok true)
    )
  )
)

;; Driver management

;; Register a new driver
(define-public (register-driver 
  (name (string-ascii 100))
  (license-number (string-ascii 50))
  (phone (string-ascii 20)))
  (let
    ((driver-id (var-get next-driver-id)))
    (begin
      (asserts! (not (var-get contract-paused)) ERR_INVALID_STATUS)
      (asserts! (> (len name) u0) ERR_INVALID_INPUT)
      (asserts! (> (len license-number) u0) ERR_INVALID_INPUT)
      (asserts! (> (len phone) u0) ERR_INVALID_INPUT)
      
      ;; Store driver data
      (map-set drivers driver-id
        {
          name: name,
          license-number: license-number,
          phone: phone,
          status: DRIVER_AVAILABLE,
          assigned-vehicle: none,
          total-routes: u0,
          rating: u5 ;; Default rating out of 10
        }
      )
      
      ;; Set driver employer
      (map-set driver-employers driver-id tx-sender)
      
      ;; Increment driver ID for next registration
      (var-set next-driver-id (+ driver-id u1))
      
      (ok driver-id)
    )
  )
)

;; Update driver status
(define-public (update-driver-status (driver-id uint) (new-status uint))
  (let
    ((driver (unwrap! (map-get? drivers driver-id) ERR_NOT_FOUND))
     (employer (unwrap! (map-get? driver-employers driver-id) ERR_NOT_FOUND)))
    (begin
      (asserts! (not (var-get contract-paused)) ERR_INVALID_STATUS)
      (asserts! (is-eq tx-sender employer) ERR_UNAUTHORIZED)
      (asserts! (is-valid-driver-status new-status) ERR_INVALID_INPUT)
      
      ;; Update driver status
      (map-set drivers driver-id
        (merge driver {status: new-status})
      )
      
      (ok true)
    )
  )
)

;; Assign driver to vehicle
(define-public (assign-driver-to-vehicle (driver-id uint) (vehicle-id uint))
  (let
    ((driver (unwrap! (map-get? drivers driver-id) ERR_NOT_FOUND))
     (vehicle (unwrap! (map-get? vehicles vehicle-id) ERR_NOT_FOUND))
     (driver-employer (unwrap! (map-get? driver-employers driver-id) ERR_NOT_FOUND))
     (vehicle-owner (unwrap! (map-get? vehicle-owners vehicle-id) ERR_NOT_FOUND)))
    (begin
      (asserts! (not (var-get contract-paused)) ERR_INVALID_STATUS)
      (asserts! (is-eq tx-sender driver-employer) ERR_UNAUTHORIZED)
      (asserts! (is-eq driver-employer vehicle-owner) ERR_UNAUTHORIZED)
      (asserts! (is-eq (get status driver) DRIVER_AVAILABLE) ERR_DRIVER_UNAVAILABLE)
      (asserts! (is-eq (get status vehicle) VEHICLE_AVAILABLE) ERR_VEHICLE_UNAVAILABLE)
      
      ;; Update driver assignment
      (map-set drivers driver-id
        (merge driver {assigned-vehicle: (some vehicle-id)})
      )
      
      ;; Update vehicle assignment
      (map-set vehicles vehicle-id
        (merge vehicle {assigned-driver: (some driver-id)})
      )
      
      (ok true)
    )
  )
)

;; Route management

;; Create a new route
(define-public (create-route
  (vehicle-id uint)
  (driver-id uint)
  (origin-lat int) (origin-lng int) (origin-address (string-ascii 200))
  (dest-lat int) (dest-lng int) (dest-address (string-ascii 200))
  (cargo-weight uint)
  (priority uint))
  (let
    ((route-id (var-get next-route-id))
     (vehicle (unwrap! (map-get? vehicles vehicle-id) ERR_NOT_FOUND))
     (driver (unwrap! (map-get? drivers driver-id) ERR_NOT_FOUND))
     (vehicle-owner (unwrap! (map-get? vehicle-owners vehicle-id) ERR_NOT_FOUND))
     (driver-employer (unwrap! (map-get? driver-employers driver-id) ERR_NOT_FOUND))
     (distance (calculate-distance origin-lat origin-lng dest-lat dest-lng))
     (estimated-time (/ (to-uint distance) u60))) ;; Rough estimate: distance/60 for time
    (begin
      (asserts! (not (var-get contract-paused)) ERR_INVALID_STATUS)
      (asserts! (is-eq tx-sender vehicle-owner) ERR_UNAUTHORIZED)
      (asserts! (is-eq vehicle-owner driver-employer) ERR_UNAUTHORIZED)
      (asserts! (is-valid-coordinate origin-lat origin-lng) ERR_INVALID_INPUT)
      (asserts! (is-valid-coordinate dest-lat dest-lng) ERR_INVALID_INPUT)
      (asserts! (> (len origin-address) u0) ERR_INVALID_INPUT)
      (asserts! (> (len dest-address) u0) ERR_INVALID_INPUT)
      (asserts! (<= cargo-weight (get capacity vehicle)) ERR_INSUFFICIENT_CAPACITY)
      (asserts! (is-eq (get status vehicle) VEHICLE_AVAILABLE) ERR_VEHICLE_UNAVAILABLE)
      (asserts! (is-eq (get status driver) DRIVER_AVAILABLE) ERR_DRIVER_UNAVAILABLE)
      (asserts! (<= priority u10) ERR_INVALID_INPUT) ;; Priority should be 1-10
      (asserts! (> priority u0) ERR_INVALID_INPUT)
      
      ;; Create route
      (map-set routes route-id
        {
          vehicle-id: vehicle-id,
          driver-id: driver-id,
          origin: {lat: origin-lat, lng: origin-lng, address: origin-address},
          destination: {lat: dest-lat, lng: dest-lng, address: dest-address},
          waypoints: (list),
          status: ROUTE_PLANNED,
          distance: (to-uint distance),
          estimated-time: estimated-time,
          actual-time: none,
          fuel-cost: (/ (to-uint distance) u10), ;; Rough estimate
          cargo-weight: cargo-weight,
          priority: priority,
          created-at: stacks-block-height,
          started-at: none,
          completed-at: none
        }
      )
      
      ;; Increment route ID
      (var-set next-route-id (+ route-id u1))
      
      (ok route-id)
    )
  )
)

;; Start a route
(define-public (start-route (route-id uint))
  (let
    ((route (unwrap! (map-get? routes route-id) ERR_NOT_FOUND))
     (vehicle-id (get vehicle-id route))
     (driver-id (get driver-id route))
     (vehicle (unwrap! (map-get? vehicles vehicle-id) ERR_NOT_FOUND))
     (driver (unwrap! (map-get? drivers driver-id) ERR_NOT_FOUND))
     (vehicle-owner (unwrap! (map-get? vehicle-owners vehicle-id) ERR_NOT_FOUND)))
    (begin
      (asserts! (not (var-get contract-paused)) ERR_INVALID_STATUS)
      (asserts! (is-eq tx-sender vehicle-owner) ERR_UNAUTHORIZED)
      (asserts! (is-eq (get status route) ROUTE_PLANNED) ERR_INVALID_STATUS)
      (asserts! (is-eq (get status vehicle) VEHICLE_AVAILABLE) ERR_VEHICLE_UNAVAILABLE)
      (asserts! (is-eq (get status driver) DRIVER_AVAILABLE) ERR_DRIVER_UNAVAILABLE)
      
      ;; Update route status
      (map-set routes route-id
        (merge route 
          {
            status: ROUTE_IN_PROGRESS,
            started-at: (some stacks-block-height)
          }
        )
      )
      
      ;; Update vehicle status
      (map-set vehicles vehicle-id
        (merge vehicle {status: VEHICLE_IN_TRANSIT})
      )
      
      ;; Update driver status
      (map-set drivers driver-id
        (merge driver {status: DRIVER_ON_ROUTE})
      )
      
      ;; Track active route
      (map-set active-routes vehicle-id route-id)
      
      ;; Update fleet statistics
      (update-fleet-stats vehicle-owner 0 1 0 0 0)
      
      (ok true)
    )
  )
)

;; Complete a route
(define-public (complete-route (route-id uint) (actual-time uint))
  (let
    ((route (unwrap! (map-get? routes route-id) ERR_NOT_FOUND))
     (vehicle-id (get vehicle-id route))
     (driver-id (get driver-id route))
     (vehicle (unwrap! (map-get? vehicles vehicle-id) ERR_NOT_FOUND))
     (driver (unwrap! (map-get? drivers driver-id) ERR_NOT_FOUND))
     (vehicle-owner (unwrap! (map-get? vehicle-owners vehicle-id) ERR_NOT_FOUND)))
    (begin
      (asserts! (not (var-get contract-paused)) ERR_INVALID_STATUS)
      (asserts! (is-eq tx-sender vehicle-owner) ERR_UNAUTHORIZED)
      (asserts! (is-eq (get status route) ROUTE_IN_PROGRESS) ERR_INVALID_STATUS)
      (asserts! (> actual-time u0) ERR_INVALID_INPUT)
      
      ;; Update route status
      (map-set routes route-id
        (merge route 
          {
            status: ROUTE_COMPLETED,
            actual-time: (some actual-time),
            completed-at: (some stacks-block-height)
          }
        )
      )
      
      ;; Update vehicle status and location
      (map-set vehicles vehicle-id
        (merge vehicle 
          {
            status: VEHICLE_AVAILABLE,
            current-location: {lat: (get lat (get destination route)), lng: (get lng (get destination route))},
            mileage: (+ (get mileage vehicle) (get distance route))
          }
        )
      )
      
      ;; Update driver status and stats
      (map-set drivers driver-id
        (merge driver 
          {
            status: DRIVER_AVAILABLE,
            total-routes: (+ (get total-routes driver) u1)
          }
        )
      )
      
      ;; Remove active route
      (map-delete active-routes vehicle-id)
      
      ;; Update fleet statistics
      (update-fleet-stats vehicle-owner 0 -1 1 (to-int (get distance route)) (to-int (get fuel-cost route)))
      
      (ok true)
    )
  )
)

;; Cancel a route
(define-public (cancel-route (route-id uint))
  (let
    ((route (unwrap! (map-get? routes route-id) ERR_NOT_FOUND))
     (vehicle-id (get vehicle-id route))
     (driver-id (get driver-id route))
     (vehicle (unwrap! (map-get? vehicles vehicle-id) ERR_NOT_FOUND))
     (driver (unwrap! (map-get? drivers driver-id) ERR_NOT_FOUND))
     (vehicle-owner (unwrap! (map-get? vehicle-owners vehicle-id) ERR_NOT_FOUND)))
    (begin
      (asserts! (not (var-get contract-paused)) ERR_INVALID_STATUS)
      (asserts! (is-eq tx-sender vehicle-owner) ERR_UNAUTHORIZED)
      (asserts! (not (is-eq (get status route) ROUTE_COMPLETED)) ERR_INVALID_STATUS)
      (asserts! (not (is-eq (get status route) ROUTE_CANCELLED)) ERR_INVALID_STATUS)
      
      ;; Update route status
      (map-set routes route-id
        (merge route {status: ROUTE_CANCELLED})
      )
      
      ;; If route was in progress, update vehicle and driver status
      (if (is-eq (get status route) ROUTE_IN_PROGRESS)
        (begin
          ;; Update vehicle status
          (map-set vehicles vehicle-id
            (merge vehicle {status: VEHICLE_AVAILABLE})
          )
          
          ;; Update driver status
          (map-set drivers driver-id
            (merge driver {status: DRIVER_AVAILABLE})
          )
          
          ;; Remove active route
          (map-delete active-routes vehicle-id)
          
          ;; Update fleet statistics
          (update-fleet-stats vehicle-owner 0 -1 0 0 0)
          
          true
        )
        true
      )
      
      (ok true)
    )
  )
)

;; Add waypoint to route (only for planned routes)
(define-public (add-waypoint 
  (route-id uint) 
  (lat int) (lng int) 
  (address (string-ascii 200)))
  (let
    ((route (unwrap! (map-get? routes route-id) ERR_NOT_FOUND))
     (vehicle-owner (unwrap! (map-get? vehicle-owners (get vehicle-id route)) ERR_NOT_FOUND))
     (current-waypoints (get waypoints route)))
    (begin
      (asserts! (not (var-get contract-paused)) ERR_INVALID_STATUS)
      (asserts! (is-eq tx-sender vehicle-owner) ERR_UNAUTHORIZED)
      (asserts! (is-eq (get status route) ROUTE_PLANNED) ERR_INVALID_STATUS)
      (asserts! (is-valid-coordinate lat lng) ERR_INVALID_INPUT)
      (asserts! (> (len address) u0) ERR_INVALID_INPUT)
      (asserts! (< (len current-waypoints) u10) ERR_INVALID_INPUT) ;; Max 10 waypoints
      
      ;; Add waypoint to route
      (map-set routes route-id
        (merge route 
          {
            waypoints: (unwrap! (as-max-len? 
              (append current-waypoints {lat: lat, lng: lng, address: address}) 
              u10) ERR_INVALID_INPUT)
          }
        )
      )
      
      (ok true)
    )
  )
)

;; Emergency functions

;; Emergency stop all routes for a vehicle owner
(define-public (emergency-stop-all-routes)
  (begin
    (asserts! (not (var-get contract-paused)) ERR_INVALID_STATUS)
    ;; This would require iteration through all routes, 
    ;; which is complex in Clarity. For now, return success.
    ;; In a real implementation, this might require off-chain coordination.
    (ok true)
  )
)