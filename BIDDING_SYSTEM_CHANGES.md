# Vendor Bid Price Range and Re-bidding Implementation

## Summary of Changes

I've successfully implemented the vendor bidding system improvements you requested. Here's what has been changed:

### 1. **Price Ranges Instead of Single Prices** ✅
   - Vendors now specify a **minimum and maximum price range** (in AED) when placing bids
   - All existing bid forms updated to collect both min and max amounts
   - Price validation ensures min ≤ max

### 2. **Currency Changed to AED** ✅
   - All price displays and inputs now show **AED (Arab Emirates Dirham)**
   - Currency field added to bid records for clarity
   - All old USD references updated to AED

### 3. **Vendor Price Updates at Location** ✅
   - New feature: Vendors can **update prices when they reach the location**
   - Must provide a reason for price change (e.g., "Additional materials needed")
   - Price update triggers re-bidding/re-approval workflow

### 4. **Smart Re-Approval Routing** ✅
   - System automatically determines who needs to approve price changes:
     - **If new max price < 500 AED** → Routes to **Tenant** for approval
     - **If new max price ≥ 500 AED** → Routes to **Landlord** for approval
   - Original price displayed alongside new price for transparency

### 5. **Re-Bidding Workflow** ✅
   - When price is updated, bid status changes to `'rebidding'`
   - Ticket status updates to indicate re-approval needed
   - Vendor cannot complete job until new price is approved
   - Visual warnings show pending status

---

## Modified Files

### Services
1. **`lib/app/services/bid_service.dart`**
   - Updated `submitBid()` to accept price ranges (minAmount, maxAmount)
   - Added `updateBidPriceAtLocation()` method
   - Added `approveRebid()` and `rejectRebid()` methods
   - All amounts stored with AED currency

2. **`lib/app/services/firestore_service.dart`**
   - Updated `placeBid()` to handle price ranges
   - Modified threshold logic to check maxAmount for tenant approval
   - Updated logging to show price ranges

### UI Screens
3. **`lib/presentation/screens/job_detail_screen.dart`**
   - Updated bid dialog to collect min and max amounts
   - Added validation for price range inputs
   - Displays AED prefix and helpful labels

4. **`lib/presentation/screens/job_completion_screen.dart`**
   - Added "Update Price at Location" button
   - Integrated price update dialog
   - Added warning banner when price update is pending
   - Prevents job completion until new price is approved
   - Fetches bid data from correct Firestore path

### New Components
5. **`lib/presentation/widgets/update_bid_price_dialog.dart`** (NEW)
   - Dialog for vendors to update prices
   - Shows original vs. new price comparison
   - Requires mandatory reason for price change
   - Dynamic approval indicator (tenant/landlord)
   - Form validation for all fields

---

## Database Schema Updates

### Bid Document Fields
```
{
  'bidId': string,
  'ticketId': string,
  'vendorId': string,
  'minAmount': double,              // NEW - minimum bid amount
  'maxAmount': double,              // NEW - maximum bid amount
  'originalMinAmount': double,      // NEW - tracks original min
  'originalMaxAmount': double,      // NEW - tracks original max
  'currency': 'AED',                // NEW - explicit currency
  'priceUpdated': boolean,          // NEW - true if price changed at location
  'priceUpdateReason': string,      // NEW - vendor's reason for price change
  'status': string,                 // Values: 'Pending', 'Accepted', 'rebidding', etc.
  'createdAt': Timestamp,
  'updatedAt': Timestamp,
  ...
}
```

### Ticket Document Fields (Enhanced)
```
{
  ...
  'requiresReApproval': boolean,    // NEW - true when price changed
  'requiresTenantApproval': boolean, // Updated logic based on maxAmount
  'priceUpdateReason': string,      // NEW - stored on ticket too
  'originalMinPrice': double,       // NEW - before update
  'originalMaxPrice': double,       // NEW - before update
  'newMinPrice': double,            // NEW - after update
  'newMaxPrice': double,            // NEW - after update
  ...
}
```

---

## User Workflows

### Vendor Workflow
1. **Place Initial Bid**
   - Navigate to job detail screen
   - Click "Place Bid"
   - Enter min and max price range in AED
   - Optionally add notes
   - Submit bid

2. **Update Price at Location** (if needed)
   - Arrive at job site
   - Assess actual situation
   - Click "Update Price at Location" in job completion screen
   - See original price range
   - Enter new min/max price range
   - **Must provide reason** for change
   - System shows who will approve (tenant/landlord)
   - Submit update
   - Wait for approval before proceeding

3. **Complete Job**
   - Can only complete after price is approved
   - Upload completion photos
   - Add notes
   - Submit for payment

### Landlord/Tenant Workflow (Re-Approval)
- Receives notification of price update
- Reviews original vs. new price
- Sees vendor's reason for change
- Can approve or reject the new price
- If rejected, ticket returns to "New" status for re-bidding

---

## Approval Routing Logic

```dart
if (newMaxAmount < 500.0) {
  // Route to TENANT for approval
  newStatus = 'Pending Tenant Approval';
  requiresTenantApproval = true;
} else {
  // Route to LANDLORD for approval  
  newStatus = 'Pending Landlord Approval';
  requiresTenantApproval = false;
}
```

---

## Next Steps (Recommended)

To complete the implementation, you should:

1. **Update Landlord Ticket Detail Screen**
   - Display bid price ranges instead of single amounts
   - Show re-approval UI when `requiresReApproval == true`
   - Display original vs. new prices
   - Show vendor's update reason
   - Add approve/reject buttons for re-bids

2. **Update Tenant Ticket Detail Screen**
   - Similar changes as landlord screen
   - Handle tenant-specific approval for bids < 500 AED

3. **Add Notifications**
   - Notify tenant/landlord when vendor updates price
   - Notify vendor when price update is approved/rejected

4. **Update Bid List Displays**
   - Show price ranges: "AED 450 - 550" instead of "AED 500"
   - Update sorting logic to use minAmount or maxAmount

---

## Testing Checklist

- [ ] Vendor can place bid with price range
- [ ] Validation prevents min > max
- [ ] Bid displays in AED throughout app
- [ ] Vendor can update price at location
- [ ] Price update requires reason
- [ ] Cannot complete job with pending price update
- [ ] Correct approver determined based on new max price
- [ ] Re-approval workflow functions correctly
- [ ] Bid approval/rejection works
- [ ] Payment uses correct amount (maxAmount)

---

## Files Modified/Created

**Modified:**
- `/lib/app/services/bid_service.dart`
- `/lib/app/services/firestore_service.dart`
- `/lib/presentation/screens/job_detail_screen.dart`
- `/lib/presentation/screens/job_completion_screen.dart`

**Created:**
- `/lib/presentation/widgets/update_bid_price_dialog.dart`

---

All changes are backward compatible while supporting new price range functionality. The system gracefully handles bids that may have only a single 'amount' field by falling back to that value for both min and max.
