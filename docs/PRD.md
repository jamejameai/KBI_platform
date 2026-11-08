# Product Requirements Document (PRD) — Cambodia Super App (Delivery MVP)

## 1. Product Overview
The **Cambodia Super App** is a Khmer-first, production-oriented platform connecting Cambodian consumers, local merchants (restaurants, food stalls, coffee shops, grocers), and motorcycle delivery drivers.

### Core Philosophy
1. **Khmer-First**: Primary UI in Khmer language with appropriate typography (Kantumruy Pro, Battambang) and natural line-heights (`1.5`).
2. **Direct Peer-to-Peer Payments**: Cash on Delivery and Direct KHQR Bakong transfers. The platform **never escrows or touches funds**.
3. **0% Platform Commission**: Free merchant registration, free driver registration, \$0 platform cut during the pilot.
4. **Bootstrapped Startup Viability**: Operating expenses kept strictly within a $100–$200 founder budget using free-tier managed infrastructure.

---

## 2. User Roles & Use Cases

### Role 1: Customer (Mobile App - Flutter)
- Register and login with Cambodian phone number (+855).
- Switch between Khmer and English instantly.
- Browse nearby open merchants filtered by category (Food, Coffee, Mart, Pharmacy).
- View item details and customize order instructions (e.g., spicy, no sugar).
- Build a cart with real-time subtotal in both KHR (៛) and USD ($).
- Set delivery drop-off location with map selection and notes.
- Place order with guaranteed zero markup.
- Track real-time order status progress (Pending -> Preparing -> Dispatched -> In Transit -> Delivered).

### Role 2: Delivery Driver (Mobile App - Flutter)
- Register profile with vehicle details (motorcycle/tuk-tuk, plate number) and submit verification documents.
- Toggle Online / Offline availability.
- View incoming job cards with pickup address, drop-off destination, distance, delivery fee, and cash collection breakdown.
- Accept job with single-tap confirmation.
- Transition delivery progress:
  1. At Merchant
  2. Confirm Pickup
  3. Arrived at Destination
  4. Confirm Delivery & Cash Received
- View daily earnings with 100% payout retention ($0 platform commission).

### Role 3: Merchant (Web Portal - React + Vite + Tailwind)
- Manage store profile, operating hours, and location.
- Manage product menu, dual KHR/USD prices, and stock availability.
- Real-time Order Inbox with audible and visual alerts.
- Accept or reject incoming orders with estimated preparation times.
- Mark orders "Ready for Pickup" to notify the dispatched driver.
- View daily sales history.

### Role 4: Super Admin (Founder Dashboard - React + Vite + Tailwind)
- Dual founder login support (Founder 1 - Tech, Founder 2 - Operations).
- Platform overview metrics (active shops, online drivers, active orders, gross volume).
- Manual and automatic driver dispatch board.
- Driver verification queue: verify National ID, Driver License, and Vehicle Registration before activation.
- Merchant verification and activation.
- Audit log monitor tracking all sensitive operations.

---

## 3. Financial & Monetary Specification
- **Currency Representation**: Dual representation across all receipts and interfaces.
  - Primary: Cambodian Riel (៛ KHR) as integer / bigint.
  - Secondary: US Dollar ($ USD) with two decimal precision (`numeric(10,2)`).
- **Exchange Rate**: Configurable in `app_settings` (default: 1 USD = 4,000 KHR).
- **Delivery Pricing Structure**:
  - Base Fee: 3,000 ៛ ($0.75) for first 2 km.
  - Per-KM Fee: 1,000 ៛ ($0.25) per additional km.
  - Platform Fee: **0 ៛ ($0.00)**.

