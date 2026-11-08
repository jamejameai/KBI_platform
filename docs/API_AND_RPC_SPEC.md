# Backend API & Trusted RPC Specification — Cambodia Super App

All business-critical operations are executed through PostgreSQL security-definer RPC functions to guarantee atomic transactions, server-side price calculation, and role-based validation.

---

## 1. `create_order_secure`
Creates an order with server-calculated price snapshots and zero client trust.

- **Security Context:** `SECURITY DEFINER` (Authenticated Customers)
- **Parameters:**
  ```json
  {
    "p_merchant_id": "UUID",
    "p_delivery_address": {
      "recipient_name": "String",
      "recipient_phone": "String",
      "address_line": "String",
      "latitude": 11.5504,
      "longitude": 104.9282,
      "delivery_instructions": "String"
    },
    "p_items": [
      {
        "product_id": "UUID",
        "quantity": 2,
        "special_instructions": "String"
      }
    ],
    "p_customer_notes": "String",
    "p_payment_method": "cash_on_delivery",
    "p_currency": "KHR"
  }
  ```
- **Returns:**
  ```json
  {
    "success": true,
    "order_id": "UUID",
    "order_number": "ORD-20261108-9914",
    "items_subtotal_khr": 20000,
    "items_subtotal_usd": 5.00,
    "delivery_fee_khr": 3000,
    "delivery_fee_usd": 0.75,
    "total_amount_khr": 23000,
    "total_amount_usd": 5.75
  }
  ```

---

## 2. `merchant_respond_order`
Allows verified merchant staff or super admins to accept or reject an incoming order.

- **Security Context:** `SECURITY DEFINER` (Merchant Staff / Super Admin)
- **Parameters:**
  - `p_order_id`: UUID
  - `p_action`: `'accept'` | `'reject'`
  - `p_rejection_reason`: Optional String
- **Returns:**
  ```json
  {
    "success": true,
    "order_id": "UUID",
    "new_status": "preparing" | "rejected_by_merchant"
  }
  ```

---

## 3. `driver_accept_job`
Atomically assigns an open delivery job to an approved online driver using `FOR UPDATE SKIP LOCKED` to prevent race conditions.

- **Security Context:** `SECURITY DEFINER` (Approved Drivers)
- **Parameters:**
  - `p_job_id`: UUID
- **Returns:**
  ```json
  {
    "success": true,
    "job_id": "UUID",
    "status": "driver_accepted"
  }
  ```

---

## 4. `driver_update_progress`
Transitions sequential delivery steps with timestamping and audit history.

- **Security Context:** `SECURITY DEFINER` (Assigned Driver / Super Admin)
- **Parameters:**
  - `p_job_id`: UUID
  - `p_step`: `'at_pickup'` | `'picked_up'` | `'arrived_destination'` | `'delivered'`
  - `p_latitude`: Optional Double
  - `p_longitude`: Optional Double
- **Returns:**
  ```json
  {
    "success": true,
    "job_id": "UUID",
    "delivery_status": "delivered",
    "order_status": "delivered"
  }
  ```

