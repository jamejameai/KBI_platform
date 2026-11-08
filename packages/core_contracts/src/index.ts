// ============================================================================
// CAMBODIA SUPER APP — CORE CONTRACTS & SHARED DOMAIN
// Enums, types, and business rules shared across Merchant, Admin, and Mobile apps.
// ============================================================================

export type AppRole = 
  | 'customer'
  | 'driver'
  | 'merchant_staff'
  | 'merchant_owner'
  | 'super_admin';

export type MerchantStatus = 
  | 'pending_verification'
  | 'active'
  | 'suspended'
  | 'closed';

export type DriverStatus = 
  | 'pending_verification'
  | 'approved'
  | 'suspended'
  | 'rejected';

export type DriverAvailability = 
  | 'offline'
  | 'online'
  | 'busy';

export type OrderStatus = 
  | 'draft'
  | 'pending_merchant'
  | 'accepted_by_merchant'
  | 'preparing'
  | 'ready_for_pickup'
  | 'driver_assigned'
  | 'driver_at_merchant'
  | 'picked_up'
  | 'out_for_delivery'
  | 'arrived_at_customer'
  | 'delivered'
  | 'completed'
  | 'rejected_by_merchant'
  | 'cancelled_by_customer'
  | 'cancelled_by_admin';

export type DeliveryStatus = 
  | 'unassigned'
  | 'offer_sent'
  | 'driver_accepted'
  | 'at_pickup'
  | 'picked_up'
  | 'arrived_destination'
  | 'delivered'
  | 'failed'
  | 'cancelled';

export type CurrencyCode = 'KHR' | 'USD';
export type PaymentMethod = 'cash_on_delivery' | 'direct_khqr_bakong';

export interface UserProfile {
  id: string;
  phone: string;
  fullName: string;
  avatarUrl?: string | null;
  preferredLanguage: 'km' | 'en';
  isPhoneVerified: boolean;
  createdAt: string;
}

export interface Merchant {
  id: string;
  ownerId: string;
  nameKm: string;
  nameEn: string;
  descriptionKm?: string;
  descriptionEn?: string;
  phone: string;
  email?: string;
  logoUrl?: string;
  bannerUrl?: string;
  status: MerchantStatus;
  isOpen: boolean;
  preparationTimeMinutes: number;
}

export interface Product {
  id: string;
  merchantId: string;
  categoryId?: string;
  nameKm: string;
  nameEn: string;
  descriptionKm?: string;
  descriptionEn?: string;
  priceKhr: number;
  priceUsd: number;
  isAvailable: boolean;
  displayOrder: number;
  images?: string[];
}

export interface OrderItem {
  id: string;
  orderId: string;
  productId: string;
  productNameKm: string;
  productNameEn: string;
  quantity: number;
  unitPriceKhr: number;
  unitPriceUsd: number;
  totalPriceKhr: number;
  totalPriceUsd: number;
  specialInstructions?: string;
}

export interface Order {
  id: string;
  orderNumber: string;
  customerId: string;
  merchantId: string;
  orderStatus: OrderStatus;
  paymentMethod: PaymentMethod;
  settlementCurrency: CurrencyCode;
  itemsSubtotalKhr: number;
  itemsSubtotalUsd: number;
  deliveryFeeKhr: number;
  deliveryFeeUsd: number;
  totalAmountKhr: number;
  totalAmountUsd: number;
  platformFeeKhr: 0; // Strictly 0
  platformFeeUsd: 0; // Strictly 0
  recipientName: string;
  recipientPhone: string;
  deliveryAddressLine: string;
  deliveryLatitude: number;
  deliveryLongitude: number;
  deliveryInstructions?: string;
  customerNotes?: string;
  rejectionReason?: string;
  createdAt: string;
  items?: OrderItem[];
}

export interface DeliveryJob {
  id: string;
  orderId: string;
  driverId?: string | null;
  deliveryStatus: DeliveryStatus;
  pickupLatitude: number;
  pickupLongitude: number;
  pickupAddress: string;
  dropoffLatitude: number;
  dropoffLongitude: number;
  dropoffAddress: string;
  driverFeeKhr: number;
  driverFeeUsd: number;
  dispatchedAt?: string;
  acceptedAt?: string;
  pickedUpAt?: string;
  deliveredAt?: string;
}

// ----------------------------------------------------------------------------
// CURRENCY & FORMATTING UTILITIES (Cambodia Standard)
// ----------------------------------------------------------------------------

/**
 * Format Riel amount with Cambodian thousands separator (comma) and Riel symbol (៛)
 */
export function formatKHR(amount: number): string {
  return `${Math.round(amount).toLocaleString('en-US')} ៛`;
}

/**
 * Format US Dollar amount with two decimal places and standard $ prefix
 */
export function formatUSD(amount: number): string {
  return `$${Number(amount).toFixed(2)}`;
}

/**
 * Format dual currency representation (common in Cambodian restaurant receipts)
 */
export function formatDualCurrency(amountKhr: number, amountUsd: number): string {
  return `${formatKHR(amountKhr)} (${formatUSD(amountUsd)})`;
}

// ----------------------------------------------------------------------------
// STATE MACHINE VALIDATION HELPERS
// ----------------------------------------------------------------------------

export const ORDER_STATUS_LABELS_KM: Record<OrderStatus, string> = {
  draft: 'ព្រាង',
  pending_merchant: 'រង់ចាំហាងយល់ព្រម',
  accepted_by_merchant: 'ហាងបានយល់ព្រម',
  preparing: 'កំពុងចម្អិន/រៀបចំ',
  ready_for_pickup: 'រួចរាល់សម្រាប់អ្នកដឹក',
  driver_assigned: 'បានចាត់តាំងអ្នកដឹកជញ្ជូន',
  driver_at_merchant: 'អ្នកដឹកបានមកដល់ហាង',
  picked_up: 'អ្នកដឹកបានទទួលទំនិញរួចរាល់',
  out_for_delivery: 'កំពុងធ្វើដំណើរទៅកាន់អតិថិជន',
  arrived_at_customer: 'អ្នកដឹកបានមកដល់ទីតាំងអ្នក',
  delivered: 'បានប្រគល់ទំនិញជោគជ័យ',
  completed: 'ការកុម្ម៉ង់បានបញ្ចប់សព្វគ្រប់',
  rejected_by_merchant: 'ហាងបានបដិសេធការកុម្ម៉ង់',
  cancelled_by_customer: 'អតិថិជនបានលុបចោល',
  cancelled_by_admin: 'អ្នកគ្រប់គ្រងបានលុបចោល'
};

export const ORDER_STATUS_LABELS_EN: Record<OrderStatus, string> = {
  draft: 'Draft',
  pending_merchant: 'Awaiting Merchant Confirmation',
  accepted_by_merchant: 'Merchant Accepted',
  preparing: 'Preparing Order',
  ready_for_pickup: 'Ready for Pickup',
  driver_assigned: 'Driver Assigned',
  driver_at_merchant: 'Driver Arrived at Merchant',
  picked_up: 'Order Picked Up',
  out_for_delivery: 'Out for Delivery',
  arrived_at_customer: 'Driver Arrived at Destination',
  delivered: 'Delivered',
  completed: 'Completed',
  rejected_by_merchant: 'Rejected by Merchant',
  cancelled_by_customer: 'Cancelled by Customer',
  cancelled_by_admin: 'Cancelled by Admin'
};

