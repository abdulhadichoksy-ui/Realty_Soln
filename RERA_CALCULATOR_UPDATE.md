# RERA Calculator Automation

## Implemented Changes

I've automated the RERA Calculator as requested, allowing it to instantly calculate rent increases based on existing property data.

### 1. **Auto-Calculating Dialog** (`ReraCalculatorDialog`)
- **New Feature**: Modified the dialog to accept optional initial values:
  - `initialRent`: The current annual rent
  - `initialPropertyType`: e.g., 'apartment_1br'
  - `initialArea`: e.g., 'Downtown Dubai'
- **Auto-Calculation**: If these values are provided, the calculator automatically runs the logic immediately upon opening, showing the allowed increase % and new rent without user input.
- **Manual Override**: Users can still manually change the values in the dialog if needed.

### 2. **Integration with Rent Renewals** (`RentRenewalScreen`)
- **Quick Access**: Replaced the static apartment icon in the property card with a tappable **Calculator Icon Button**.
- **Smart Linking**: Clicking this button opens the RERA Calculator pre-filled with that specific property's details (Rent, Type, Area).
- **Result**: The user sees the breakdown of the calculation (Average Market Rent, Eligibility, etc.) with a single tap.

### How to Use
1. Go to the **Rent Renewals** screen.
2. Find a property card.
3. Tap the **Calculator Icon** (calculator symbol inside the blue circle).
4. The RERA Calculator opens and instantly displays the result for that property.

---

**Files Modified:**
- `lib/presentation/widgets/rera_calculator_dialog.dart`
- `lib/presentation/screens/rent_renewal_screen.dart`
